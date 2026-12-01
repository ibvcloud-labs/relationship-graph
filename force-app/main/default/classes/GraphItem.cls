/**
 * One row of graph input: a node, plus the link to its parent.
 *
 * This is deliberately the shape a SOQL loop already produces, so building a
 * graph is a loop and nothing more:
 *
 *   List<GraphItem> rows = new List<GraphItem>();
 *   for (Account a : [SELECT Id, ParentId FROM Account
 *                     WHERE ParentId = :recordId WITH USER_MODE]) {
 *       rows.add(new GraphItem(a.Id, a.ParentId));
 *   }
 *   return RelationshipGraph.build(rows);
 *
 * That example sets no labels, types, nodes or edges. RelationshipGraph derives
 * all of it from the record ids.
 */
global class GraphItem {

    /**
     * Identifies the node. Required, and unique within the list.
     *
     * A String rather than an Id so a node need not be a record - use any
     * stable string for grouping nodes, totals, or records from an external
     * system. Nodes whose id is not a record id are not clickable, which is
     * usually what you want for something with nowhere to navigate to.
     *
     *   item.id = a.Id;              // a record
     *   item.id = 'region-emea';     // a grouping node of your own
     */
    @AuraEnabled global String id;

    /**
     * The node this one hangs from. An edge is drawn from parent to child.
     *
     * Null for a root. A parent referenced here needs no row of its own - it
     * still becomes a node, so you can query only children and get the parents
     * for free.
     *
     * To give a node several parents, repeat the row with a different parentId.
     * You get one node and one edge per row, which is how a product shared
     * across two opportunities is expressed:
     *
     *   rows.add(new GraphItem(productId, opportunityOneId));
     *   rows.add(new GraphItem(productId, opportunityTwoId));
     */
    @AuraEnabled global String parentId;

    /**
     * Text shown on the node, truncated on screen if long.
     *
     * Leave it blank when id is a record id and it is read from that object's
     * Name field, one query per object type. Set it for nodes that have no
     * record behind them, or to override what the record says.
     *
     *   item.label = 'EMEA';                  // a node with no record
     *   item.label = a.Name + ' (' + a.BillingCountry + ')';
     */
    @AuraEnabled global String label;

    /**
     * Groups nodes for colouring, and is shown beneath the label.
     *
     * Any string. Colours are assigned in order of first appearance, so the
     * renderer never needs to know what your objects are. Leave it blank when
     * id is a record id and the SObject label is used - 'Account', 'Contact'.
     *
     *   item.type = 'Subsidiary';   // your own categories, not object names
     */
    @AuraEnabled global String type;

    /**
     * Text drawn on the edge coming from parentId.
     *
     * Use it for whatever explains the connection - a percentage, a quantity, a
     * role. A graph whose lines are unlabelled loses most of its meaning.
     *
     *   item.edgeLabel = ownership.Percentage__c + '%';
     *   item.edgeLabel = lineItem.Quantity + ' units';
     */
    @AuraEnabled global String edgeLabel;

    /**
     * Style of the edge coming from parentId. Only 'dashed' is recognised;
     * anything else draws a solid line.
     *
     * Useful for marking a weaker or indirect relationship.
     *
     *   item.edgeStyle = acr.IsDirect ? null : 'dashed';
     */
    @AuraEnabled global String edgeStyle;

    /**
     * Marks the node the graph is about: it gets a heavier border, and the
     * layout is organised around it.
     *
     * Set it on one row, normally the record whose page the component is on.
     * It also decides what survives when maxNodes trims the graph - nodes
     * nearest the focus are kept.
     */
    @AuraEnabled global Boolean focus;

    /** An empty row, for when you prefer to set fields one at a time. */
    global GraphItem() {}

    /**
     * The common case: a node and its parent.
     *
     *   new GraphItem(contact.Id, contact.AccountId)
     *   new GraphItem(account.Id, null)            // a root
     */
    global GraphItem(String id, String parentId) {
        this.id = id;
        this.parentId = parentId;
    }
}
