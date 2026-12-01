@IsTest
private class RelationshipGraphTest {

    private static Account makeAccount(String name, Id parentId) {
        return new Account(Name = name, ParentId = parentId);
    }

    @IsTest
    static void buildsNodesAndEdgesFromFlatRows() {
        List<GraphItem> items = new List<GraphItem>();
        GraphItem root = new GraphItem('n1', null);
        root.label = 'Root';
        root.type = 'Account';
        root.focus = true;
        items.add(root);

        GraphItem child = new GraphItem('n2', 'n1');
        child.label = 'Child';
        child.type = 'Contact';
        child.edgeLabel = '75%';
        child.edgeStyle = 'dashed';
        items.add(child);

        GraphPayload g = RelationshipGraph.build(items);

        Assert.areEqual(2, g.nodes.size(), 'Both rows should become nodes');
        Assert.areEqual(1, g.edges.size(), 'The parent link should become one edge');
        Assert.areEqual('n1', g.options.focusNodeId, 'Focus should be carried through');
        Assert.areEqual('n1', g.edges[0].source, 'Edge runs parent to child');
        Assert.areEqual('n2', g.edges[0].target, 'Edge runs parent to child');
        Assert.areEqual('75%', g.edges[0].label, 'Edge label should survive');
        Assert.areEqual('dashed', g.edges[0].style, 'Edge style should survive');
        Assert.isFalse(g.truncated, 'A two node graph is not truncated');
    }

    @IsTest
    static void repeatedRowGivesSecondParentNotDuplicateNode() {
        List<GraphItem> items = new List<GraphItem>{
            new GraphItem('p1', null),
            new GraphItem('p2', null),
            new GraphItem('shared', 'p1'),
            new GraphItem('shared', 'p2')
        };

        GraphPayload g = RelationshipGraph.build(items);

        Assert.areEqual(3, g.nodes.size(), 'The shared child must appear once');
        Assert.areEqual(2, g.edges.size(), 'Both parent links must be kept');
    }

    @IsTest
    static void duplicateEdgeIsCollapsed() {
        List<GraphItem> items = new List<GraphItem>{
            new GraphItem('a', null),
            new GraphItem('b', 'a'),
            new GraphItem('b', 'a')
        };

        GraphPayload g = RelationshipGraph.build(items);

        Assert.areEqual(2, g.nodes.size(), 'Repeated identical rows collapse');
        Assert.areEqual(1, g.edges.size(), 'The same edge must not be drawn twice');
    }

    @IsTest
    static void parentWithoutItsOwnRowStillBecomesANode() {
        List<GraphItem> items = new List<GraphItem>{ new GraphItem('child', 'ghostParent') };

        GraphPayload g = RelationshipGraph.build(items);

        Assert.areEqual(2, g.nodes.size(), 'The referenced parent is created for you');
        Assert.areEqual(1, g.edges.size(), 'And the edge to it is kept');
    }

    @IsTest
    static void firstNonBlankLabelWins() {
        GraphItem withLabel = new GraphItem('x', null);
        withLabel.label = 'Real name';
        List<GraphItem> items = new List<GraphItem>{ withLabel, new GraphItem('x', null) };

        GraphPayload g = RelationshipGraph.build(items);

        Assert.areEqual(1, g.nodes.size(), 'Same id is one node');
        Assert.areEqual('Real name', g.nodes[0].label, 'A later bare row must not erase the label');
    }

    @IsTest
    static void selfReferenceDoesNotCreateAnEdge() {
        GraphPayload g = RelationshipGraph.build(
            new List<GraphItem>{ new GraphItem('loop', 'loop') }
        );

        Assert.areEqual(1, g.nodes.size(), 'Still a node');
        Assert.areEqual(0, g.edges.size(), 'But no self loop edge');
    }

    @IsTest
    static void derivesLabelAndTypeFromRealRecordIds() {
        Account parent = makeAccount('Northwind Group', null);
        insert parent;
        Account child = makeAccount('Northwind UK', parent.Id);
        insert child;

        // Deliberately supply nothing but ids.
        List<GraphItem> items = new List<GraphItem>{
            new GraphItem(parent.Id, null),
            new GraphItem(child.Id, parent.Id)
        };

        Test.startTest();
        GraphPayload g = RelationshipGraph.build(items);
        Test.stopTest();

        Map<String, GraphPayload.Node> byId = new Map<String, GraphPayload.Node>();
        for (GraphPayload.Node n : g.nodes) byId.put(n.id, n);

        Assert.areEqual('Northwind Group', byId.get(parent.Id).label, 'Label comes from the Name field');
        Assert.areEqual('Account', byId.get(parent.Id).type, 'Type comes from the SObject label');
        Assert.areEqual('Northwind UK', byId.get(child.Id).label, 'Child label derived too');
    }

    @IsTest
    static void explicitValuesBeatDerivedOnes() {
        Account a = makeAccount('Stored Name', null);
        insert a;

        GraphItem item = new GraphItem(a.Id, null);
        item.label = 'Caller wins';
        item.type = 'Custom';

        GraphPayload g = RelationshipGraph.build(new List<GraphItem>{ item });

        Assert.areEqual('Caller wins', g.nodes[0].label, 'Caller supplied label is not overwritten');
        Assert.areEqual('Custom', g.nodes[0].type, 'Caller supplied type is not overwritten');
    }

    @IsTest
    static void trimKeepsNodesNearestTheFocus() {
        // A chain 0-1-2-...-9, focused on one end.
        List<GraphItem> items = new List<GraphItem>();
        GraphItem root = new GraphItem('n0', null);
        root.focus = true;
        root.label = 'n0';
        items.add(root);
        for (Integer i = 1; i < 10; i++) {
            GraphItem g = new GraphItem('n' + i, 'n' + (i - 1));
            g.label = 'n' + i;
            items.add(g);
        }

        GraphPayload g = RelationshipGraph.build(items, 4);

        Assert.isTrue(g.truncated, 'Ten nodes into a cap of four is a trim');
        Assert.areEqual(10, g.totalNodes, 'The pre-trim total is reported');
        Assert.areEqual(4, g.nodes.size(), 'The cap is respected');

        Set<String> kept = new Set<String>();
        for (GraphPayload.Node n : g.nodes) kept.add(n.id);
        Assert.isTrue(kept.contains('n0'), 'The focus is always kept');
        Assert.isTrue(kept.contains('n1'), 'Nearest neighbours are kept');
        Assert.isFalse(kept.contains('n9'), 'The far end is dropped');

        for (GraphPayload.Edge e : g.edges) {
            Assert.isTrue(kept.contains(e.source) && kept.contains(e.target),
                'No edge may dangle after trimming');
        }
    }

    @IsTest
    static void trimWithoutFocusFallsBackToInputOrder() {
        List<GraphItem> items = new List<GraphItem>();
        for (Integer i = 0; i < 6; i++) {
            GraphItem g = new GraphItem('n' + i, null);
            g.label = 'n' + i;
            items.add(g);
        }

        GraphPayload g = RelationshipGraph.build(items, 3);

        Assert.areEqual(3, g.nodes.size(), 'Cap respected');
        Assert.areEqual('n0', g.nodes[0].id, 'Input order is preserved');
    }

    @IsTest
    static void invalidInputFailsLoudly() {
        try {
            RelationshipGraph.build(null);
            Assert.fail('A null list should be rejected');
        } catch (GraphException e) {
            Assert.isTrue(e.getMessage().contains('required'), 'Message should say what is wrong');
        }

        try {
            RelationshipGraph.build(new List<GraphItem>{ new GraphItem(null, 'p') });
            Assert.fail('A blank id should be rejected');
        } catch (GraphException e) {
            Assert.isTrue(e.getMessage().contains('index 0'), 'Message should name the offending row');
        }
    }


}
