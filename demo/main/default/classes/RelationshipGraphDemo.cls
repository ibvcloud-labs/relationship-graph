/**
 * Example data source: an Account with its parent, its children and their
 * contacts. Exists so the component renders real records on install without
 * anyone writing Apex first.
 *
 * Note how little it does - one row per record, no nodes or edges assembled by
 * hand, and no label or type set. RelationshipGraph derives all of that.
 */
global with sharing class RelationshipGraphDemo implements GraphSource {

    /**
     * GraphSource entry point. This is the whole contract a customer class has
     * to satisfy - the packaged component finds it by name and calls this.
     */
    global GraphPayload getGraph(Id recordId) {
        return getAccountGraph(recordId);
    }

    /** Levels of Account hierarchy to walk below the focus record. */
    private static final Integer MAX_DEPTH = 3;

    @AuraEnabled(cacheable=true)
    global static GraphPayload getAccountGraph(Id recordId) {
        if (recordId == null) {
            throw new GraphException('A record id is required.');
        }

        List<Account> roots = [
            SELECT Id, ParentId FROM Account WHERE Id = :recordId WITH USER_MODE LIMIT 1
        ];
        if (roots.isEmpty()) {
            throw new GraphException('That Account does not exist or is not visible to you.');
        }

        List<GraphItem> items = new List<GraphItem>();
        Account root = roots[0];

        GraphItem focus = new GraphItem(root.Id, root.ParentId);
        focus.focus = true;
        items.add(focus);

        Set<Id> accountIds = new Set<Id>{ root.Id };
        if (root.ParentId != null) accountIds.add(root.ParentId);

        // Walk down the hierarchy one level at a time. Querying per level
        // rather than per record is what keeps SOQL out of a loop - the same
        // discipline any real traversal needs.
        Set<Id> frontier = new Set<Id>{ root.Id };
        for (Integer depth = 0; depth < MAX_DEPTH && !frontier.isEmpty(); depth++) {
            List<Account> children = [
                SELECT Id, ParentId FROM Account
                WHERE ParentId IN :frontier WITH USER_MODE LIMIT 200
            ];
            frontier = new Set<Id>();
            for (Account child : children) {
                items.add(new GraphItem(child.Id, child.ParentId));
                accountIds.add(child.Id);
                frontier.add(child.Id);
            }
        }

        for (Contact c : [
            SELECT Id, AccountId FROM Contact
            WHERE AccountId IN :accountIds WITH USER_MODE LIMIT 100
        ]) {
            items.add(new GraphItem(c.Id, c.AccountId));
        }

        return RelationshipGraph.build(items);
    }
}
