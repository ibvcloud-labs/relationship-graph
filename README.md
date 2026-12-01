# Relationship Graph for Salesforce

Explore how Salesforce records connect. Use the built-in Account graph to see a
hierarchy, contacts, and optionally open opportunities, or point the component
at an Apex data source of your own. The renderer works with any set of nodes
and edges and uses no third-party libraries.

![Synthetic Northwind account graph with accounts, contacts and opportunities](docs/assets/relationship-graph-northwind.png)

**Try it without Salesforce:** from the repository root, run
`python3 -m http.server 8790 --bind 127.0.0.1` and open
<http://localhost:8790/preview/>. Switch samples or layouts, drag nodes, and zoom.
The preview uses synthetic data and does not connect to Salesforce.

**Salesforce setup and Apex examples:** see the [usage guide](docs/USAGE.md).

## What is here

```
force-app/  Salesforce source: graph UI, layout, Apex data model and sources
demo/       Optional Salesforce demo app and synthetic sample graphs
preview/    Browser demo that imports the same graph layout code
test/       Local Node tests for the shared layout, samples, and navigation
```

## Using it

```html
<c-relationship-graph
    graph={graph}
    layout-name="auto"
    height="520"
    onnodeclick={handleNodeClick}>
</c-relationship-graph>
```

Pass an object or a JSON string to `graph`. Layout options are `auto`,
`layered`, `force`, and `preset`. Public methods: `setGraph(json)`,
`relayout(name)`, and `fit()`.
Emits `nodeclick` with the source node object.

## The JSON

```json
{
  "nodes": [
    { "id": "a1", "label": "Northwind Group", "type": "Account" },
    { "id": "a2", "label": "Northwind East", "type": "Account" }
  ],
  "edges": [
    { "id": "e1", "source": "a1", "target": "a2", "label": "75%", "style": "dashed" }
  ],
  "options": { "focusNodeId": "a1" }
}
```

Only `id` on a node and `source`/`target` on an edge are required. `type` is an
arbitrary string — colours are assigned by order of first appearance, which is
what keeps the renderer object-agnostic. Invalid JSON surfaces a specific
message in the component (duplicate id, unknown edge target) rather than
rendering an empty box.

## Layout

`layered` is a Sugiyama-style pass: BFS ranking from the focus node, then
barycenter sweeps to reduce edge crossings. `force` is spring-electrical with a
cooling schedule. Both are deterministic — no `Math.random` — so the same graph
always produces the same picture. `auto` picks by edge density.

The component targets ~100 rendered nodes. Above that, readability fails before
performance does; the intended answer is expand-on-demand, not more nodes.

## Local checks

Run `npm test` with Node.js 20 or newer. The tests do not require installing
dependencies or connecting to Salesforce.

## Deploy from source

Start in a Salesforce sandbox, Developer Edition, or scratch org that does not
already contain Relationship Graph. Install Salesforce CLI and run these
commands from this repository's root. Replace `graph-dev` with your org alias
if you already have one.

```bash
sf org login web --alias graph-dev
sf project deploy start --target-org graph-dev --source-dir force-app --test-level RunLocalTests
sf org assign permset --target-org graph-dev --name Relationship_Graph_User
```

In Lightning App Builder, add **Relationship Graph** to an Account record page.
Keep the Apex class name set to `StandardAccountGraph`, save and activate the
page, then open an Account with related records. Assign **Relationship Graph
User** to the users who should be able to load the graph. See the
[usage guide](docs/USAGE.md) for details.

### Optional demo

To try the example app instead, deploy the core and demo together to a
disposable org, then grant both permission sets:

```bash
sf project deploy start --target-org graph-dev --source-dir force-app --source-dir demo --test-level RunLocalTests
sf org assign permset --target-org graph-dev --name Relationship_Graph_User --name Relationship_Graph_Access
sf apex run --target-org graph-dev --file scripts/seed-demo-data.apex
```

From the App Launcher, open **Relationship Graph Demo**. In the live graph's
Account picker, select **Northwind Group** and click **Northwind UK** to open
the underlying Salesforce record. Do not load the sample records in production.

## Notes for later

- SVG `<marker>` cannot be used — LWC templates reject camelCase attributes like
  `refX`. Arrowheads are computed polygons instead.
- Drag repaints are coalesced to one per animation frame.
- `fit()` retries across frames because the container can measure 0x0 on first
  paint (App Builder panels, collapsed tabs).
- Not yet built: expand/collapse and focus history, saved positions
  (`preset` layout reads `node.position` but nothing writes it), export.

## Feeding it your own data

To add a custom source, write **one Apex class and no JavaScript**. Implement `GraphSource`:

```apex
global with sharing class MyAccountGraph implements GraphSource {
    global GraphPayload getGraph(Id recordId) {
        List<GraphItem> rows = new List<GraphItem>();
        for (Account a : [SELECT Id, ParentId FROM Account
                          WHERE ParentId = :recordId WITH USER_MODE]) {
            rows.add(new GraphItem(a.Id, a.ParentId));
        }
        return RelationshipGraph.build(rows);
    }
}
```

Then drop **Relationship Graph** on a page and set *Apex class name* to
`MyAccountGraph`. `GraphService` resolves the name, instantiates the class,
calls it through the interface, and hands the payload to the renderer.

`System.Callable` is accepted as an alternative to `GraphSource`, for classes
that cannot be `global`.

`recordId` is the page's record on a record page, and null on an app or home
page - handle null if you support both.

The renderer never inspects what you return. It has no concept of levels,
hierarchy, or which objects are involved: it renders the nodes and edges it is
given.

## Demo data

`scripts/seed-demo-data.apex` creates a four-level Northwind hierarchy with
contacts, for trying the live-data component. Every record carries
`Description = 'RELATIONSHIP_MAP_DEMO'`, so `scripts/delete-demo-data.apex`
removes exactly those and nothing else.

```bash
sf apex run --file scripts/seed-demo-data.apex -o <org>
sf apex run --file scripts/delete-demo-data.apex -o <org>
```

## License

[MIT](LICENSE).
