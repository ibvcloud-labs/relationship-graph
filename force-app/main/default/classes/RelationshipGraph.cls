/**
 * Turns a flat List<GraphItem> into the payload the relationshipGraph LWC renders.
 *
 * The whole point is that callers never build nodes and edges by hand. They
 * emit one row per record - which is what a SOQL loop already produces - and
 * this class owns the parts that are easy to get wrong: de-duplication,
 * multi-parent handling, label/type derivation, field-level security, and the
 * node ceiling.
 *
 * Sharing and FLS are enforced here, once, rather than in every caller. All
 * enrichment queries run WITH USER_MODE; records the running user cannot see
 * come back as '(No access)' rather than leaking a name or silently vanishing.
 */
global with sharing class RelationshipGraph {

    /**
     * How many nodes are drawn when a caller does not say.
     *
     * A hundred is about as much as anyone can read on one screen, so this is a
     * legibility judgement rather than a technical limit. It is a default, not a
     * ceiling: pass any number to build(), or set maxNodes on GraphSettings, and
     * that wins. Larger values are honoured - layouts simply grow crowded well
     * before anything technical gives way.
     *
     * Public rather than global: a data source overrides the value, it does not
     * need to read ours.
     */
    public static final Integer DEFAULT_MAX_NODES = 100;

    /**
     * Turn rows into a graph, drawing at most DEFAULT_MAX_NODES nodes.
     *
     *   return RelationshipGraph.build(rows);
     *
     * Nodes are de-duplicated by id and edges by parent-and-child, so repeating
     * a row to give a node a second parent adds an edge rather than a node.
     * Labels and types left blank are derived from the record ids, one query
     * per object type, enforcing the running user's field-level security.
     *
     * Throws GraphException if the list is null or a row has a blank id.
     */
    global static GraphPayload build(List<GraphItem> items) {
        return build(items, DEFAULT_MAX_NODES);
    }

    /**
     * Turn rows into a graph, drawing at most maxNodes nodes.
     *
     *   return RelationshipGraph.build(rows, settings.maxNodesOr(100));
     *
     * When the limit is reached and a row was marked focus, the nodes nearest
     * the focus are kept and the periphery is dropped, so what remains is the
     * part of the graph the record actually relates to. Without a focus, rows
     * are kept in the order supplied. Edges left pointing at a dropped node are
     * removed, and the result reports truncated and totalNodes.
     *
     * Null or zero falls back to DEFAULT_MAX_NODES.
     */
    global static GraphPayload build(List<GraphItem> items, Integer maxNodes) {
        if (items == null) {
            throw new GraphException('Graph items list is required.');
        }
        Integer cap = (maxNodes == null || maxNodes <= 0) ? DEFAULT_MAX_NODES : maxNodes;

        // Insertion order is tracked explicitly: Apex Map iteration order is not
        // guaranteed, and the output must be deterministic.
        List<String> nodeOrder = new List<String>();
        Map<String, GraphPayload.Node> nodes = new Map<String, GraphPayload.Node>();
        List<String> edgeOrder = new List<String>();
        Map<String, GraphPayload.Edge> edges = new Map<String, GraphPayload.Edge>();
        String focusId;

        for (Integer i = 0; i < items.size(); i++) {
            GraphItem item = items[i];
            if (item == null || String.isBlank(item.id)) {
                throw new GraphException('Item at index ' + i + ' is missing an id.');
            }

            GraphPayload.Node n = nodes.get(item.id);
            if (n == null) {
                n = newNode(item.id);
                nodes.put(item.id, n);
                nodeOrder.add(item.id);
            }
            // First non-blank value wins, so a later bare row never erases a
            // label an earlier row supplied.
            if (String.isBlank(n.label) && String.isNotBlank(item.label)) n.label = item.label;
            if (String.isBlank(n.type) && String.isNotBlank(item.type)) n.type = item.type;
            if (item.focus == true && focusId == null) focusId = item.id;

            if (String.isBlank(item.parentId) || item.parentId == item.id) {
                continue; // a root, or a self-reference we quietly ignore
            }

            // A parent that has no row of its own still becomes a node. That is
            // what lets you query only children and get the parents for free.
            if (!nodes.containsKey(item.parentId)) {
                nodes.put(item.parentId, newNode(item.parentId));
                nodeOrder.add(item.parentId);
            }

            String key = item.parentId + '>' + item.id;
            if (!edges.containsKey(key)) {
                GraphPayload.Edge e = new GraphPayload.Edge();
                e.id = key;
                e.source = item.parentId;
                e.target = item.id;
                e.label = item.edgeLabel;
                e.style = item.edgeStyle;
                edges.put(key, e);
                edgeOrder.add(key);
            }
        }

        enrich(nodes);
        return assemble(nodeOrder, nodes, edgeOrder, edges, focusId, cap);
    }

    private static GraphPayload.Node newNode(String id) {
        GraphPayload.Node n = new GraphPayload.Node();
        n.id = id;
        return n;
    }

    /**
     * Fill in any label/type the caller left blank, for nodes whose id is a real
     * record Id. One query per SObject type - never one per record.
     */
    private static void enrich(Map<String, GraphPayload.Node> nodes) {
        Map<SObjectType, Set<Id>> byType = new Map<SObjectType, Set<Id>>();

        for (GraphPayload.Node n : nodes.values()) {
            if (String.isNotBlank(n.label) && String.isNotBlank(n.type)) continue;
            Id recordId = toId(n.id);
            if (recordId == null) continue;
            SObjectType t = recordId.getSObjectType();
            if (!byType.containsKey(t)) byType.put(t, new Set<Id>());
            byType.get(t).add(recordId);
        }

        for (SObjectType t : byType.keySet()) {
            DescribeSObjectResult d = t.getDescribe();
            Set<Id> ids = byType.get(t);
            String objectLabel = d.getLabel();
            String nameField = nameFieldFor(d);

            Set<Id> seen = new Set<Id>();
            if (nameField != null && d.isAccessible() && d.isQueryable()) {
                // Static analysis flags this as possible SOQL injection. It is not:
                // neither concatenated value can come from a caller. nameField is
                // read from this object's own field map by nameFieldFor(), and the
                // object name is read from the describe of an SObjectType obtained
                // from a record id prefix. The only caller-supplied values are the
                // ids, and they are bound rather than concatenated. Accessibility
                // is checked above, and the query runs in user mode.
                String soql = 'SELECT Id, ' + nameField + ' FROM ' + d.getName() +
                              ' WHERE Id IN :ids WITH USER_MODE';
                for (SObject r : Database.query(soql)) {
                    seen.add(r.Id);
                    GraphPayload.Node n = nodes.get(String.valueOf(r.Id));
                    if (n == null) continue;
                    if (String.isBlank(n.label)) n.label = String.valueOf(r.get(nameField));
                    if (String.isBlank(n.type)) n.type = objectLabel;
                }
            }

            // Anything the USER_MODE query did not return is invisible to this
            // user. Say so plainly instead of falling back to a raw record id.
            for (Id missing : ids) {
                if (seen.contains(missing)) continue;
                GraphPayload.Node n = nodes.get(String.valueOf(missing));
                if (n == null) continue;
                if (String.isBlank(n.label)) n.label = '(No access)';
                if (String.isBlank(n.type)) n.type = objectLabel;
            }
        }
    }

    private static String nameFieldFor(DescribeSObjectResult d) {
        for (SObjectField f : d.fields.getMap().values()) {
            DescribeFieldResult fd = f.getDescribe();
            if (fd.isNameField() && fd.isAccessible()) return fd.getName();
        }
        return null; // some objects genuinely have no name field
    }

    private static Id toId(String value) {
        try {
            return (Id) value;
        } catch (Exception e) {
            return null; // synthetic node id, not a record
        }
    }

    /**
     * Apply the node ceiling and drop any edge left dangling.
     *
     * With a focus node we keep its nearest neighbours by breadth-first search,
     * so trimming removes the periphery rather than an arbitrary tail.
     */
    private static GraphPayload assemble(
        List<String> nodeOrder,
        Map<String, GraphPayload.Node> nodes,
        List<String> edgeOrder,
        Map<String, GraphPayload.Edge> edges,
        String focusId,
        Integer cap
    ) {
        GraphPayload payload = new GraphPayload();
        payload.totalNodes = nodeOrder.size();
        payload.options.focusNodeId = focusId;

        List<String> keptOrder = nodeOrder;
        if (nodeOrder.size() > cap) {
            payload.truncated = true;
            keptOrder = (focusId != null)
                ? nearest(focusId, nodeOrder, edges.values(), cap)
                : firstN(nodeOrder, cap);
        }

        Set<String> kept = new Set<String>(keptOrder);
        for (String id : keptOrder) {
            payload.nodes.add(nodes.get(id));
        }
        for (String key : edgeOrder) {
            GraphPayload.Edge e = edges.get(key);
            if (kept.contains(e.source) && kept.contains(e.target)) {
                payload.edges.add(e);
            }
        }
        return payload;
    }

    private static List<String> firstN(List<String> ids, Integer n) {
        List<String> out = new List<String>();
        for (String id : ids) {
            if (out.size() >= n) break;
            out.add(id);
        }
        return out;
    }

    private static List<String> nearest(
        String focusId,
        List<String> nodeOrder,
        List<GraphPayload.Edge> allEdges,
        Integer cap
    ) {
        Map<String, List<String>> adjacency = new Map<String, List<String>>();
        for (String id : nodeOrder) adjacency.put(id, new List<String>());
        for (GraphPayload.Edge e : allEdges) {
            adjacency.get(e.source).add(e.target);
            adjacency.get(e.target).add(e.source);
        }

        List<String> kept = new List<String>{ focusId };
        Set<String> visited = new Set<String>{ focusId };
        List<String> queue = new List<String>{ focusId };
        Integer head = 0;

        while (head < queue.size() && kept.size() < cap) {
            String current = queue[head++];
            for (String next : adjacency.get(current)) {
                if (visited.contains(next)) continue;
                visited.add(next);
                kept.add(next);
                queue.add(next);
                if (kept.size() >= cap) break;
            }
        }

        // Disconnected components never reach the queue; top up in input order
        // so the cap is actually used rather than left short.
        for (String id : nodeOrder) {
            if (kept.size() >= cap) break;
            if (!visited.contains(id)) {
                visited.add(id);
                kept.add(id);
            }
        }
        return kept;
    }
}
