@IsTest
private class StandardAccountGraphTest {

    private static Account acct(String name, Id parentId) {
        return new Account(Name = name, ParentId = parentId);
    }

    @TestSetup
    static void setup() {
        Account top = acct('Top Co', null);
        insert top;
        Account mid = acct('Mid Co', top.Id);
        insert mid;
        Account low = acct('Low Co', mid.Id);
        insert low;
        insert new List<Contact>{
            new Contact(LastName = 'Alpha', AccountId = top.Id),
            new Contact(LastName = 'Beta', AccountId = mid.Id)
        };
    }

    private static Id idFor(String name) {
        return [SELECT Id FROM Account WHERE Name = :name LIMIT 1].Id;
    }

    @IsTest
    static void defaultsToHierarchyPlusContacts() {
        Test.startTest();
        GraphPayload g = new StandardAccountGraph().getGraph(idFor('Top Co'));
        Test.stopTest();

        Assert.areEqual(idFor('Top Co'), g.options.focusNodeId, 'Focus is the requested record');
        Assert.areEqual(5, g.nodes.size(), 'Three accounts plus two contacts');
        Assert.areEqual(4, g.edges.size(), 'Two hierarchy links plus two contact links');
    }

    @IsTest
    static void includesTheParentForContextAbove() {
        Test.startTest();
        GraphPayload g = new StandardAccountGraph().getGraph(idFor('Mid Co'));
        Test.stopTest();

        Set<String> ids = new Set<String>();
        for (GraphPayload.Node n : g.nodes) ids.add(n.id);
        Assert.isTrue(ids.contains(String.valueOf(idFor('Top Co'))),
            'The parent should appear, giving a level of context above the focus');
    }

    @IsTest
    static void disabledParentDoesNotBringInItsRelatedRecords() {
        Id topId = idFor('Top Co');
        Id midId = idFor('Mid Co');
        Id lowId = idFor('Low Co');
        Contact midContact = [SELECT Id FROM Contact WHERE AccountId = :midId LIMIT 1];
        Opportunity parentOpportunity = new Opportunity(
            Name = 'Parent renewal',
            AccountId = topId,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30)
        );
        insert parentOpportunity;

        GraphSettings settings = new GraphSettings();
        settings.includeParent = false;
        settings.includeOpenOpportunities = true;

        Test.startTest();
        GraphPayload withoutParent = new StandardAccountGraph().getGraph(midId, settings);
        settings.includeParent = true;
        GraphPayload withParent = new StandardAccountGraph().getGraph(midId, settings);
        Test.stopTest();

        Set<String> withoutParentIds = new Set<String>();
        for (GraphPayload.Node node : withoutParent.nodes) withoutParentIds.add(node.id);
        Assert.areEqual(
            new Set<String>{ String.valueOf(midId), String.valueOf(lowId), String.valueOf(midContact.Id) },
            withoutParentIds,
            'No parent, parent contact or parent opportunity should appear when parent is disabled'
        );
        for (GraphPayload.Edge link : withoutParent.edges) {
            Assert.areNotEqual(String.valueOf(topId), link.source, 'No edge should reference the omitted parent');
            Assert.areNotEqual(String.valueOf(topId), link.target, 'No edge should reference the omitted parent');
        }

        Set<String> withParentIds = new Set<String>();
        for (GraphPayload.Node node : withParent.nodes) withParentIds.add(node.id);
        Assert.isTrue(withParentIds.contains(String.valueOf(topId)), 'A visible enabled parent appears');
        Assert.isTrue(withParentIds.contains(String.valueOf(parentOpportunity.Id)),
            'Related records are included for a visible enabled parent');
    }

    @IsTest
    static void depthLimitsHowFarDown() {
        GraphSettings shallow = new GraphSettings();
        shallow.depth = 1;
        shallow.includeContacts = false;
        shallow.includeParent = false;

        Test.startTest();
        GraphPayload g = new StandardAccountGraph().getGraph(idFor('Top Co'), shallow);
        Test.stopTest();

        Assert.areEqual(2, g.nodes.size(), 'One level down reaches Mid Co but not Low Co');
    }

    @IsTest
    static void contactsCanBeTurnedOff() {
        GraphSettings noPeople = new GraphSettings();
        noPeople.includeContacts = false;

        Test.startTest();
        GraphPayload g = new StandardAccountGraph().getGraph(idFor('Top Co'), noPeople);
        Test.stopTest();

        Assert.areEqual(3, g.nodes.size(), 'Accounts only');
    }

    @IsTest
    static void openOpportunitiesAreOptionalAndLabelled() {
        insert new Opportunity(
            Name = 'Renewal', AccountId = idFor('Top Co'),
            StageName = 'Prospecting', CloseDate = Date.today().addDays(30)
        );
        GraphSettings withOpps = new GraphSettings();
        withOpps.includeContacts = false;
        withOpps.includeOpenOpportunities = true;

        Test.startTest();
        GraphPayload g = new StandardAccountGraph().getGraph(idFor('Top Co'), withOpps);
        Test.stopTest();

        Assert.areEqual(4, g.nodes.size(), 'Three accounts plus the open opportunity');
        Boolean labelled = false;
        for (GraphPayload.Edge e : g.edges) {
            if (e.label == 'Prospecting') labelled = true;
        }
        Assert.isTrue(labelled, 'The opportunity edge should carry its stage');
    }

    @IsTest
    static void emptyWithoutARecordContext() {
        GraphPayload g = new StandardAccountGraph().getGraph(null);

        Assert.areEqual(0, g.nodes.size(), 'An app page has no record to draw around');
    }

    @IsTest
    static void unknownRecordDrawsNothingRatherThanThrowing() {
        // A Contact id on a component configured for Accounts: wrong, but the
        // page must stay usable rather than showing an error.
        Id contactId = [SELECT Id FROM Contact LIMIT 1].Id;

        Test.startTest();
        GraphPayload g = new StandardAccountGraph().getGraph(contactId);
        Test.stopTest();

        Assert.areEqual(0, g.nodes.size(), 'Not an Account, so nothing to draw');
    }

    @IsTest
    static void settingsFromTheComponentReachTheSource() {
        // Values cross from JavaScript untyped, so the source must cope with a
        // string where an integer is meant and a string where a boolean is.
        Map<String, Object> asStrings = new Map<String, Object>{
            'depth' => '1', 'includeContacts' => 'false', 'includeParent' => 'false'
        };

        Test.startTest();
        GraphPayload g = GraphService.getGraph('StandardAccountGraph', idFor('Top Co'), asStrings);
        Test.stopTest();

        Assert.areEqual(2, g.nodes.size(),
            'Depth 1 with no contacts, even though every value arrived as a string');
    }

    @IsTest
    static void unsetSettingsFallBackToTheSourceDefaults() {
        // Every field null: the source should behave as if nothing was configured.
        GraphPayload g = new StandardAccountGraph().getGraph(idFor('Top Co'), new GraphSettings());

        Assert.areEqual(5, g.nodes.size(), 'Null settings mean defaults, not "off"');
    }

    @IsTest
    static void unknownKeysFromTheComponentAreIgnored() {
        Map<String, Object> odd = new Map<String, Object>{
            'somethingElse' => 'ignored', 'depth' => 1, 'includeContacts' => false
        };

        GraphPayload g = GraphService.getGraph('StandardAccountGraph', idFor('Top Co'), odd);

        Assert.areEqual(2, g.nodes.size(), 'Unrecognised keys must not break the graph');
    }

    @IsTest
    static void maxNodesTrimsAndReportsWhatWasLeftOut() {
        GraphSettings capped = new GraphSettings();
        capped.maxNodes = 2;

        Test.startTest();
        GraphPayload g = new StandardAccountGraph().getGraph(idFor('Top Co'), capped);
        Test.stopTest();

        Assert.areEqual(2, g.nodes.size(), 'The limit is honoured');
        Assert.isTrue(g.truncated, 'And the caller is told the graph is partial');
        Assert.areEqual(5, g.totalNodes, 'Along with how much there was');

        Set<String> kept = new Set<String>();
        for (GraphPayload.Node n : g.nodes) kept.add(n.id);
        Assert.isTrue(kept.contains(String.valueOf(idFor('Top Co'))),
            'The focus record survives trimming');
    }

    @IsTest
    static void maxNodesAboveTheDefaultIsHonoured() {
        GraphSettings wide = new GraphSettings();
        wide.maxNodes = 500;

        GraphPayload g = new StandardAccountGraph().getGraph(idFor('Top Co'), wide);

        Assert.areEqual(5, g.nodes.size(), 'Everything fits, so nothing is trimmed');
        Assert.isFalse(g.truncated, 'And nothing is reported as left out');
    }

    @IsTest
    static void resolvesByNameThroughGraphService() {
        Test.startTest();
        GraphPayload g = GraphService.getGraph('StandardAccountGraph', idFor('Top Co'), null);
        Test.stopTest();

        Assert.areEqual(5, g.nodes.size(),
            'Reached exactly as the component reaches it, by name');
    }
}
