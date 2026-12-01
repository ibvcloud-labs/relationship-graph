/**
 * Built-in data source: an Account hierarchy, optionally with its people and
 * open opportunities.
 *
 * Makes the package usable without writing Apex - an administrator configures
 * it from the component's properties in Lightning App Builder. It is resolved
 * by name like any other data source, so it also serves as a worked example for
 * anyone writing their own.
 *
 * Deliberately public rather than global. This is the ready-made component: it
 * is meant to be used as it comes, configured from the component properties.
 * Anyone needing something else writes their own GraphSource and keeps the
 * rendering - they do not extend or wrap this one. What they depend on is the
 * class *name* they type into the component, and resolution happens inside the
 * package, so the type never needs to be reachable from outside.
 *
 * Depth and row counts are bounded because the renderer caps what it draws at
 * around a hundred nodes; returning more costs queries and changes nothing on
 * screen.
 */
public with sharing class StandardAccountGraph implements ConfigurableGraphSource {

    /** Depth guard. Deep hierarchies hit the node cap long before this. */
    private static final Integer MAX_DEPTH = 5;

    /** Per-query row guard, so one sprawling branch cannot dominate the map. */
    private static final Integer QUERY_LIMIT = 200;

    /** Runs when the component supplies no settings. */
    public GraphPayload getGraph(Id recordId) {
        return getGraph(recordId, new GraphSettings());
    }

    /** Runs when the component passes its configuration through. */
    public GraphPayload getGraph(Id recordId, GraphSettings settings) {
        GraphSettings s = (settings == null) ? new GraphSettings() : settings;
        return build(recordId, s);
    }

    private GraphPayload build(Id recordId, GraphSettings settings) {
        List<GraphItem> rows = new List<GraphItem>();
        if (recordId == null) {
            return RelationshipGraph.build(rows); // app or home page: no context
        }

        List<Account> roots = [
            SELECT Id, ParentId FROM Account WHERE Id = :recordId WITH USER_MODE LIMIT 1
        ];
        if (roots.isEmpty()) {
            // Not an Account, or not visible. An empty map beats an exception -
            // the component says "nothing to draw" and the page stays usable.
            return RelationshipGraph.build(rows);
        }

        Account root = roots[0];
        // A visible child may expose its ParentId field even when the parent
        // record itself is not visible. Only use a confirmed visible parent
        // for links and queries for its related records.
        Id visibleParentId;
        if (settings.includeParentOr(true) && root.ParentId != null) {
            Id candidateParentId = root.ParentId;
            List<Account> parents = [
                SELECT Id FROM Account WHERE Id = :candidateParentId WITH USER_MODE LIMIT 1
            ];
            if (!parents.isEmpty()) {
                visibleParentId = parents[0].Id;
            }
        }

        GraphItem focus = new GraphItem(root.Id, visibleParentId);
        focus.focus = true;
        rows.add(focus);

        Set<Id> accountIds = new Set<Id>{ root.Id };
        if (visibleParentId != null) {
            accountIds.add(visibleParentId);
        }

        // Walk down one level at a time: one query per level, never one per
        // record. This is what keeps a deep hierarchy affordable.
        Set<Id> frontier = new Set<Id>{ root.Id };
        Integer depth = Math.max(1, Math.min(settings.depthOr(3), MAX_DEPTH));
        for (Integer i = 0; i < depth && !frontier.isEmpty(); i++) {
            List<Account> children = [
                SELECT Id, ParentId FROM Account
                WHERE ParentId IN :frontier WITH USER_MODE LIMIT :QUERY_LIMIT
            ];
            frontier = new Set<Id>();
            for (Account child : children) {
                rows.add(new GraphItem(child.Id, child.ParentId));
                accountIds.add(child.Id);
                frontier.add(child.Id);
            }
        }

        if (settings.includeContactsOr(true)) {
            for (Contact c : [
                SELECT Id, AccountId FROM Contact
                WHERE AccountId IN :accountIds WITH USER_MODE LIMIT :QUERY_LIMIT
            ]) {
                rows.add(new GraphItem(c.Id, c.AccountId));
            }
        }

        if (settings.includeOpenOpportunitiesOr(false)) {
            for (Opportunity o : [
                SELECT Id, AccountId, StageName FROM Opportunity
                WHERE AccountId IN :accountIds AND IsClosed = false
                WITH USER_MODE LIMIT :QUERY_LIMIT
            ]) {
                GraphItem row = new GraphItem(o.Id, o.AccountId);
                row.edgeLabel = o.StageName;
                rows.add(row);
            }
        }

        return RelationshipGraph.build(rows, settings.maxNodesOr(RelationshipGraph.DEFAULT_MAX_NODES));
    }
}
