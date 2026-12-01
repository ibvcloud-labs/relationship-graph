/**
 * Tests for the sample data source. Lives beside it in the demo directory,
 * outside the package, so packaged tests only ever cover packaged code.
 */
@IsTest
private class RelationshipGraphDemoTest {

    @IsTest
    static void returnsHierarchyAndContacts() {
        Account parent = new Account(Name = 'Parent Co');
        insert parent;
        Account child = new Account(Name = 'Sub A', ParentId = parent.Id);
        insert child;
        insert new Contact(LastName = 'Whitfield', AccountId = parent.Id);

        Test.startTest();
        GraphPayload g = RelationshipGraphDemo.getAccountGraph(parent.Id);
        Test.stopTest();

        Assert.areEqual(parent.Id, g.options.focusNodeId, 'The requested record is the focus');
        Assert.areEqual(3, g.nodes.size(), 'Parent, child account and contact');
        Assert.areEqual(2, g.edges.size(), 'Parent to child, and parent to contact');
    }

    @IsTest
    static void descendsMoreThanOneLevel() {
        Account top = new Account(Name = 'Top');
        insert top;
        Account mid = new Account(Name = 'Mid', ParentId = top.Id);
        insert mid;
        Account low = new Account(Name = 'Low', ParentId = mid.Id);
        insert low;

        Test.startTest();
        GraphPayload g = RelationshipGraphDemo.getAccountGraph(top.Id);
        Test.stopTest();

        Assert.areEqual(3, g.nodes.size(), 'The grandchild must be reached, not just the child');
    }

    @IsTest
    static void rejectsAMissingRecord() {
        try {
            RelationshipGraphDemo.getAccountGraph(null);
            Assert.fail('A null id should be rejected');
        } catch (GraphException e) {
            Assert.isTrue(e.getMessage().contains('required'), 'Should explain the problem');
        }
    }

    @IsTest
    static void satisfiesTheGraphSourceContract() {
        Account a = new Account(Name = 'Interface Check');
        insert a;

        Test.startTest();
        GraphPayload g = GraphService.getGraph('RelationshipGraphDemo', a.Id, null);
        Test.stopTest();

        Assert.areEqual(1, g.nodes.size(), 'Resolved and called by name, like any customer class');
        Assert.areEqual(a.Id, g.options.focusNodeId, 'And honours the record context');
    }
}
