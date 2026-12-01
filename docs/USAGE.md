# Relationship Graph — usage guide

Draws any set of records as a relationship map. The component has no idea what
an Account or an Opportunity is: you hand it nodes and edges, it renders them.

There are no third-party runtime libraries. The renderer and layout code live in
this repository.

---

## What the source contains

The core source includes the graph engine, its Lightning component, a built-in
Account data source, and the user permission set. It does not add any app,
tabs, or demo records to the org.

| | |
|---|---|
| `relationshipGraph` | The renderer. SVG, drag, pan, zoom |
| `graphLayout` | Layout maths |
| `graphNavigation` | Decides which nodes can be opened |
| `relationshipGraphPanel` | The component you place on a page |
| `GraphSource` | The interface you implement |
| `GraphItem` / `GraphPayload` | Input row and wire format |
| `RelationshipGraph` | The builder |
| `GraphService` | Resolves and calls your class |
| `GraphException` | Typed failures |
| `Relationship_Graph_User` | Permission set granting execute access to `GraphService` |

The sample app, demo data source and fixtures live in the repository's `demo/`
directory. They are deployable for evaluation and are not part of `force-app/`.

## 1. Deploy to Salesforce

Follow the [source deployment steps](../README.md#deploy-from-source) in a
sandbox or development org. No managed package or namespace registration is
needed. Core deployment does not add the graph to any pages automatically.

**About the permission set.** Assign **Relationship Graph User**
(`Relationship_Graph_User`) to anyone who should load the map. It grants access
to `GraphService`, not access to the underlying Salesforce records.

## 2. Add the built-in Account graph (no code)

1. Assign **Relationship Graph User** to the people who will view the graph.
2. In Lightning App Builder, edit an Account record page and add **Relationship Graph**.
3. Keep **Apex class name** set to `StandardAccountGraph`. Choose the number of
   levels and whether to include contacts or open opportunities.
4. Save and activate the page for the intended users. Open an Account with related
   records and check the graph with a user who has the permission set.

The built-in Account graph checks access to the parent before adding a node,
link, or related records for that parent. Before rollout, test as a
non-admin user who can see a child Account but not its parent: the visible
child and its visible related records should appear, but the hidden parent and
its links should not.

### Optional source demo

Follow the [demo steps](../README.md#optional-demo) in a disposable development
org. The **Relationship Graph Demo** app shows live Account data and a separate
synthetic example. To try it without Salesforce, use the
[browser preview](../README.md#relationship-graph-for-salesforce).

## 3. Point it at your own data

Write **one Apex class**. No JavaScript, no component of your own.

```apex
global with sharing class MyAccountGraph implements GraphSource {
    global GraphPayload getGraph(Id recordId) {
        List<GraphItem> rows = new List<GraphItem>();

        for (Account a : [
            SELECT Id, ParentId FROM Account
            WHERE ParentId = :recordId WITH USER_MODE
        ]) {
            rows.add(new GraphItem(a.Id, a.ParentId));
        }

        return RelationshipGraph.build(rows);
    }
}
```

Then in Lightning App Builder, drag **Relationship Graph** onto a page and set
**Apex class name** to `MyAccountGraph`.

That is the whole integration. GraphService resolves the name, instantiates the
class, calls it, and renders whatever comes back. Your custom source is
responsible for passing only records, relationships, and labels the viewer
may see. The builder enforces user access when it looks up missing labels, but
does not remove IDs, links, or values supplied by a custom source.

### Requirements on your class

- use `global` as in the examples
- a no-argument constructor
- implements `GraphSource` (or `System.Callable`, if it cannot be `global`)

`recordId` is the page's record on a record page, and **null** on an app or home
page. Handle null if your component sits on both.

---

## `GraphItem` — the input row

One row per record: a node, plus the link to its parent. This is deliberately
the shape a SOQL loop already produces.

| Field | Required | Effect |
|---|---|---|
| `id` | **yes** | Node identity. A `String`, so synthetic nodes are allowed |
| `parentId` | no | Draws an edge from the parent to this node. Null for a root |
| `label` | no | Box text. Derived from the record's Name field when blank |
| `type` | no | Node category, drives colour. Derived from the SObject label when blank |
| `edgeLabel` | no | Text on the edge from `parentId`, e.g. `75%` |
| `edgeStyle` | no | `dashed` draws a dashed edge. Anything else is solid |
| `focus` | no | Heavier border, and the root the layout organises around |

### Rules worth knowing

**Multiple parents: repeat the row.** Same `id`, different `parentId`. You get
one node and two edges. This is ordinary — one Product on two Opportunities, one
Contact at two Accounts — so the renderer handles graphs, not just trees.

**Parents need no row of their own.** Reference a `parentId` that never appears
as an `id` and it still becomes a node. So you can query only children and get
the parents for free.

**First non-blank value wins.** A later bare row never erases a label an earlier
row supplied.

**Self-references are ignored.** `id == parentId` produces a node and no edge.

---

## What gets derived, and what it costs

Leave `label` and `type` blank and the builder fills them in:

- **Type** — from the record id's own prefix. No query at all.
- **Label** — from that object's Name field. **One query per object type**, never
  per record.

So query count grows with the number of object types and your traversal depth,
not with the number of nodes. A 16-node, three-level graph costs about 7 queries
of the 100 available.

Supply both fields yourself and none of this runs.

### Security

All derivation queries run `WITH USER_MODE`, so field-level security and sharing
are enforced by the built-in source rather than by each caller. If a custom source supplies the ID of an inaccessible record, the builder may
render a **(No access)** label, but the ID and edge remain in its response. Do not
pass IDs, relationships or labels the viewer may not see.

Your own `GraphSource` query is your responsibility. Use `WITH USER_MODE` there
too.

---

## `RelationshipGraph.build()`

```apex
GraphPayload p = RelationshipGraph.build(rows);          // caps at 100 nodes
GraphPayload p = RelationshipGraph.build(rows, 250);     // explicit cap
```

Beyond roughly 100 nodes a map stops being readable, so the builder trims. With a
`focus` row it keeps the nodes nearest the focus by breadth-first search, so what
falls away is the periphery. Edges are never left dangling.

The payload reports what happened:

| Field | Meaning |
|---|---|
| `truncated` | True when the cap was applied |
| `totalNodes` | Node count before trimming, so you can say "100 of 340" |

---

## Component properties

| Property | Default | Notes |
|---|---|---|
| **Apex class name** | StandardAccountGraph | Your `GraphSource` class. `MyClass` or `myns.MyClass` |
| **Title** | Relationship Graph | Card heading |
| **Layout** | auto | `auto`, `layered`, `force`, `preset` |
| **Height (px)** | 520 | Canvas height |
| **Levels below the record** | 3 | Depth of children to include |
| **Include parent** | on | One level of context above the record |
| **Include contacts** | on | Contacts of every account in the graph |
| **Include open opportunities** | off | Labelled with their stage |
| **Maximum nodes** | 100 | See the note below |

The last four are passed to the data source as settings. The built-in Account
source reads all of them, so an administrator can reshape the graph without
touching Apex. A custom source reads whichever keys it recognises.

To accept them in your own class, implement `ConfigurableGraphSource`
instead of `GraphSource`:

```apex
global with sharing class MyGraph implements ConfigurableGraphSource {
    global GraphPayload getGraph(Id recordId) {
        return getGraph(recordId, null);          // no settings supplied
    }
    global GraphPayload getGraph(Id recordId, Map<String, Object> settings) {
        Integer depth = settings != null && settings.get('depth') != null
            ? Integer.valueOf(settings.get('depth')) : 3;
        ...
    }
}
```

### Layouts

- **layered** — ranks nodes by depth, then reduces edge crossings. The right
  choice for hierarchies and anything directed.
- **force** — spring simulation. Better for peer networks and clusters.
- **preset** — uses `node.position` from the payload, for saved arrangements.
- **auto** — picks `layered` or `force` from edge density.

Layouts are deterministic: the same graph always draws the same picture.

---

## About the node limit

Around 100 nodes is roughly what a person can read on one screen, so the default
is a judgement about legibility rather than a technical ceiling.

Higher values are honoured. They are also untested territory: expect the layout
to grow crowded and edges to become hard to follow well before anything
technical gives way. Raise it when you genuinely need the whole picture, and
judge the result by whether you can still read it.

When the limit bites, the graph keeps the nodes nearest the focus record and
reports what it left out, so the component can say "100 of 340" rather than
quietly showing a subset.

## Troubleshooting

Every configuration failure names itself.

| Message | Cause |
|---|---|
| *No Apex class configured* | The **Apex class name** property is empty |
| *Apex class "X" was not found* | Misspelled, or not `global` |
| *Could not create "X"* | No public or global no-argument constructor |
| *"X" must implement GraphSource* | The class implements neither contract |
| *"X" returned null* | Return an empty `GraphPayload` instead |
| *"X" threw ...* | Your code failed; the original message is included |
| *Node at index 3 is missing an id* | A row has a blank `id` |

**Nothing appears after deployment.** The core source adds no app or tab. Place **Relationship Graph** on a Lightning page and set its **Apex class
name** property. If you deployed the demo source, assign the
**Relationship Graph Access** permission set as well — deployed tabs and apps are
hidden from every profile by default, System Administrator included.

**Clicking a node does nothing.** Only nodes whose `id` is a real record id
navigate. Synthetic ids are inert by design, and show a grab cursor rather than a
pointer to signal it.

---

## What Graph does not do

Stated plainly so you can plan around it:

- No expand/collapse or focus history yet — the node cap trims instead
- No export
- Colours come from a fixed palette and cannot yet be set from the payload
- `preset` reads `node.position`, but nothing writes positions back
- No keyboard navigation or screen-reader support in the canvas
