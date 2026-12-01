/**
 * Worked example of a customer data source: an Account, its parent, its direct
 * children, and the contacts of all of them.
 *
 * This is the whole integration surface. Note what it does NOT do - it sets no
 * labels, no types, and builds no nodes or edges. It emits one row per record
 * and RelationshipGraph derives the rest.
 *
 * Copy this into your own org as a starting point. It is not part of the
 * package.
 */
global with sharing class AccountGraphSource implements GraphSource {

    global GraphPayload getGraph(Id recordId) {
        List<GraphItem> rows = new List<GraphItem>();
        if (recordId == null) {
            return RelationshipGraph.build(rows); // app/home page: no record context
        }

        List<Account> roots = [
            SELECT Id, ParentId FROM Account WHERE Id = :recordId WITH USER_MODE LIMIT 1
        ];
        if (roots.isEmpty()) {
            return RelationshipGraph.build(rows);
        }

        Account root = roots[0];
        GraphItem focus = new GraphItem(root.Id, root.ParentId);
        focus.focus = true;
        rows.add(focus);

        Set<Id> accountIds = new Set<Id>{ root.Id };
        for (Account child : [
            SELECT Id, ParentId FROM Account WHERE ParentId = :recordId WITH USER_MODE LIMIT 200
        ]) {
            rows.add(new GraphItem(child.Id, child.ParentId));
            accountIds.add(child.Id);
        }

        for (Contact c : [
            SELECT Id, AccountId FROM Contact
            WHERE AccountId IN :accountIds WITH USER_MODE LIMIT 200
        ]) {
            rows.add(new GraphItem(c.Id, c.AccountId));
        }

        return RelationshipGraph.build(rows);
    }
}
