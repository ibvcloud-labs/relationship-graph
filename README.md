# Relationship Graph for Salesforce

Add an interactive map to an Account page in Lightning. The built-in view shows how accounts are related, who the contacts are, and, if you choose, which opportunities are open. No custom code is needed to configure the Account page.

## For Salesforce admins

### 1. Install Relationship Graph

**Start in a sandbox.** Open the matching Salesforce install link, sign in to the org where you want Graph, choose **Install for Admins Only**, and click **Install**. You don't need Salesforce CLI or an installation key.

| Destination | Install version 1.0.0.1 |
|---|---|
| Sandbox | [Install in a sandbox](https://test.salesforce.com/packaging/installPackage.apexp?p0=04tVk000000UTuDIAW) |
| Production or Developer Edition | [Install in production or a Developer Edition org](https://login.salesforce.com/packaging/installPackage.apexp?p0=04tVk000000UTuDIAW) |

Salesforce lists the unlocked package as **Relationship Map**. It contains the **Relationship Graph** component and permission set, but does not change your pages or load sample records. This version was built from [the public MIT source at `2e3164d`](https://github.com/ibvcloud-labs/relationship-graph/tree/2e3164d0461b6080c953dcb3287f06a3a493f3b2).

Use the package for a fresh install in an org without its own namespace. If you already deployed Graph from source or installed an earlier build, test the change in a sandbox before switching. Developers can still [deploy from source](#deploy-from-source).

### 2. Give users access

In Salesforce, go to **Setup → Permission Sets → Relationship Graph User → Manage Assignments → Add Assignments**. Select the people who should use the graph, starting with your test user. The permission set lets them run the graph; it does not grant access to Accounts, Contacts, or Opportunities they could not already see.

### 3. Add the graph to an Account page

1. In Lightning Experience, open an **Account** with related records. Click the gear icon, then **Edit Page** to open Lightning App Builder.
2. Under **Custom**, find **Relationship Graph**. Drag it to a wide section of the page so people have room to explore the map.
3. Leave **Apex class name** set to `StandardAccountGraph`. The defaults include the parent, children up to three levels down, and contacts. Turn on **Include open opportunities** if you want deals shown as well.
4. Click **Save**. For a new page, click **Activate** and assign it to the intended app, record type, and profiles. For an already active page, saving publishes the edit to its existing audience. See [Salesforce’s page activation guide](https://help.salesforce.com/s/articleView?id=sf.lightning_app_builder_customize_lex_pages_activate.htm&language=en_US&type=5).
5. Reopen the Account as a non-admin test user with the permission set. Confirm that the graph loads, clicking an Account opens its record, and records the user cannot access are not shown.

![Example Account graph with accounts, contacts and opportunities](docs/assets/relationship-graph-northwind.png)

If the graph does not appear, check that the user is opening the **Lightning record page** you edited. If they see the card but no records, check their permission set and record access. See the [usage guide](docs/USAGE.md) for available settings and troubleshooting.

## For developers

The renderer accepts custom nodes and edges, works with your own Apex data source, and uses no third-party runtime libraries.

### Deploy from source

1. On GitHub, choose **Code → Download ZIP**, then unzip it.
2. Install the [Salesforce CLI](https://developer.salesforce.com/tools/salesforcecli). Open a terminal in the unzipped folder, where you can see `sfdx-project.json`.
3. Sign in to your **sandbox**, then deploy the component. Run these commands one at a time and wait for the deployment to succeed:

```bash
sf org login web --instance-url https://test.salesforce.com --alias graph-sandbox
sf project deploy start --target-org graph-sandbox --source-dir force-app --test-level RunLocalTests
```

If you use a Developer Edition org instead, omit `--instance-url https://test.salesforce.com` and use a distinct alias. Use this route instead of the browser package if you want to deploy and maintain the source yourself. It adds the component and permission set without changing existing pages or adding sample records.

**Try it without Salesforce:** from the repository root, run `python3 -m http.server 8790 --bind 127.0.0.1` and open <http://localhost:8790/preview/>. The preview uses synthetic data and does not connect to Salesforce.

### What is here

```
force-app/  Salesforce source: graph UI, layout, Apex data model and sources
demo/       Optional Salesforce demo app and synthetic sample graphs
preview/    Browser demo that imports the same graph layout code
test/       Local Node tests for the shared layout, samples, and navigation
```

### Using it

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

### The JSON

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

### Layout

`layered` is a Sugiyama-style pass: BFS ranking from the focus node, then
barycenter sweeps to reduce edge crossings. `force` is spring-electrical with a
cooling schedule. Both are deterministic — no `Math.random` — so the same graph
always produces the same picture. `auto` picks by edge density.

The component targets ~100 rendered nodes. Above that, readability fails before
performance does; the intended answer is expand-on-demand, not more nodes.

### Local checks

Run `npm test` with Node.js 20 or newer. The tests do not require installing
dependencies or connecting to Salesforce.

### Optional demo

To try the example app instead, deploy the core and demo together to a
disposable org, then grant both permission sets. Sign in with the alias `graph-dev` or replace it below with your own alias:

```bash
sf project deploy start --target-org graph-dev --source-dir force-app --source-dir demo --test-level RunLocalTests
sf org assign permset --target-org graph-dev --name Relationship_Graph_User --name Relationship_Graph_Access
sf apex run --target-org graph-dev --file scripts/seed-demo-data.apex
```

From the App Launcher, open **Relationship Graph Demo**. In the live graph's
Account picker, select **Northwind Group** and click **Northwind UK** to open
the underlying Salesforce record. Do not load the sample records in production.

### Notes for later

- SVG `<marker>` cannot be used — LWC templates reject camelCase attributes like
  `refX`. Arrowheads are computed polygons instead.
- Drag repaints are coalesced to one per animation frame.
- `fit()` retries across frames because the container can measure 0x0 on first
  paint (App Builder panels, collapsed tabs).
- Not yet built: expand/collapse and focus history, saved positions
  (`preset` layout reads `node.position` but nothing writes it), export.

### Feeding it your own data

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

### Demo data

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
