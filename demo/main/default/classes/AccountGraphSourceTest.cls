@IsTest
private class AccountGraphSourceTest {

    @IsTest
    static void mapsAccountHierarchyAndContacts() {
        Account parent = new Account(Name = 'Parent Co');
        insert parent;
        Account child = new Account(Name = 'Sub A', ParentId = parent.Id);
        insert child;
        insert new Contact(LastName = 'Whitfield', AccountId = parent.Id);

        Test.startTest();
        GraphPayload g = new AccountGraphSource().getGraph(parent.Id);
        Test.stopTest();

        Assert.areEqual(parent.Id, g.options.focusNodeId, 'Focus is the requested record');
        Assert.areEqual(3, g.nodes.size(), 'Parent, child account and contact');
        Assert.areEqual(2, g.edges.size(), 'Parent to child, parent to contact');
    }

    @IsTest
    static void emptyWithoutARecordContext() {
        GraphPayload g = new AccountGraphSource().getGraph(null);

        Assert.areEqual(0, g.nodes.size(), 'An app page has no record to draw around');
    }

    @IsTest
    static void resolvesThroughGraphServiceByName() {
        Account a = new Account(Name = 'By Name');
        insert a;

        Test.startTest();
        GraphPayload g = GraphService.getGraph('AccountGraphSource', a.Id, null);
        Test.stopTest();

        Assert.areEqual(1, g.nodes.size(), 'Found, instantiated and called by name');
    }
}
