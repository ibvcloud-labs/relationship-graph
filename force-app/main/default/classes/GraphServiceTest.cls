@IsTest
public class GraphServiceTest {

    /** A well-behaved customer implementation. */
    public class GoodSource implements GraphSource {
        public GraphPayload getGraph(Id recordId) {
            return RelationshipGraph.build(new List<GraphItem>{
                new GraphItem('root', null),
                new GraphItem('child', 'root')
            });
        }
    }

    /** The Callable route, for classes that cannot be global. */
    public class CallableSource implements Callable {
        public Object call(String action, Map<String, Object> args) {
            if (action != 'getGraph') return null;
            return RelationshipGraph.build(new List<GraphItem>{ new GraphItem('only', null) });
        }
    }

    public class CallableReturningJunk implements Callable {
        public Object call(String action, Map<String, Object> args) {
            return 'not a payload';
        }
    }

    public class NullSource implements GraphSource {
        public GraphPayload getGraph(Id recordId) {
            return null;
        }
    }

    public class ExplodingSource implements GraphSource {
        public GraphPayload getGraph(Id recordId) {
            throw new GraphException('deliberate failure');
        }
    }

    /** Implements neither contract. */
    public class NotASource {
        public String hello() {
            return 'hi';
        }
    }

    private static String expectFailure(String className) {
        try {
            GraphService.getGraph(className, null, null);
            Assert.fail('Expected ' + className + ' to be rejected');
        } catch (AuraHandledException e) {
            return e.getMessage();
        }
        return null;
    }

    @IsTest
    static void resolvesAndCallsAGraphSource() {
        GraphPayload g = GraphService.getGraph('GraphServiceTest.GoodSource', null, null);

        Assert.areEqual(2, g.nodes.size(), 'The customer class supplied two nodes');
        Assert.areEqual(1, g.edges.size(), 'And one edge');
    }

    @IsTest
    static void acceptsACallableImplementation() {
        GraphPayload g = GraphService.getGraph('GraphServiceTest.CallableSource', null, null);

        Assert.areEqual(1, g.nodes.size(), 'Callable is an equally valid route');
    }

    @IsTest
    static void passesTheRecordIdThrough() {
        Account a = new Account(Name = 'Ctx');
        insert a;

        // GoodSource ignores it, but the call must accept and forward an Id.
        GraphPayload g = GraphService.getGraph('GraphServiceTest.GoodSource', a.Id, null);

        Assert.areEqual(2, g.nodes.size(), 'Call succeeds with a record context');
    }

    @IsTest
    static void blankClassNameIsExplained() {
        String message = expectFailure('');
        Assert.isTrue(message.contains('No Apex class configured'),
            'Should tell the admin to set the property, got: ' + message);
    }

    @IsTest
    static void unknownClassIsExplained() {
        String message = expectFailure('NoSuchClassAnywhere');
        Assert.isTrue(message.contains('was not found'),
            'Should say the class was not found, got: ' + message);
    }

    @IsTest
    static void wrongInterfaceIsExplained() {
        String message = expectFailure('GraphServiceTest.NotASource');
        Assert.isTrue(message.contains('must implement GraphSource'),
            'Should name the contract, got: ' + message);
    }

    @IsTest
    static void nullPayloadIsExplained() {
        String message = expectFailure('GraphServiceTest.NullSource');
        Assert.isTrue(message.contains('returned null'),
            'Should explain what to return instead, got: ' + message);
    }

    @IsTest
    static void callableReturningTheWrongTypeIsExplained() {
        String message = expectFailure('GraphServiceTest.CallableReturningJunk');
        Assert.isTrue(message.contains('GraphPayload'),
            'Should say what the return type must be, got: ' + message);
    }

    @IsTest
    static void customerExceptionIsSurfacedWithContext() {
        String message = expectFailure('GraphServiceTest.ExplodingSource');
        Assert.isTrue(message.contains('deliberate failure'),
            'The original message must survive, got: ' + message);
        Assert.isTrue(message.contains('ExplodingSource'),
            'And it must name the offending class, got: ' + message);
    }

}
