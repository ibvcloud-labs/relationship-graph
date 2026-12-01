/**
 * The bridge between the packaged component and customer-written Apex.
 *
 * The component is configured with a class name. This resolves that name,
 * instantiates it, and calls it through GraphSource - so the package renders
 * whatever it is handed without knowing anything about the objects involved.
 *
 * System.Callable is accepted as an alternative to GraphSource. Callable is
 * built for crossing namespace boundaries, so it is the safer route for a
 * subscriber class that cannot be global.
 */
global with sharing class GraphService {

    /**
     * Find a data source by name, run it, and return the graph it produced.
     *
     * The component calls this, and so can your own Lightning component:
     *
     *   import getGraph from '@salesforce/apex/IBVC.GraphService.getGraph';
     *   const graph = await getGraph({
     *       apexClassName: 'MyAccountGraph', recordId, settings: { depth: 2 }
     *   });
     *
     * apexClassName may be bare ('MyAccountGraph') or qualified
     * ('theirns.MyAccountGraph'). The class must have a no-argument
     * constructor and be global, so it can be reached across namespaces.
     *
     * settings are the component's configuration. When the class implements
     * ConfigurableGraphSource they are converted to GraphSettings and passed
     * to it; otherwise the single-argument entry point runs and they are
     * ignored. Pass null when there are none.
     *
     * Every failure raises an AuraHandledException whose message says what to
     * fix - class not found, missing constructor, wrong interface, null return
     * - including the class name, since misconfiguration is the usual cause.
     */
    @AuraEnabled(cacheable=true)
    global static GraphPayload getGraph(
        String apexClassName, Id recordId, Map<String, Object> settings
    ) {
        if (String.isBlank(apexClassName)) {
            throw error('No Apex class configured. Set the "Apex class name" property on this component.');
        }

        Type t = resolve(apexClassName.trim());
        if (t == null) {
            throw error('Apex class "' + apexClassName + '" was not found. Check the spelling, ' +
                        'and that the class is global with a no-argument constructor.');
        }

        Object instance;
        try {
            instance = t.newInstance();
        } catch (Exception e) {
            throw error('Could not create "' + apexClassName + '". It needs a public or global ' +
                        'no-argument constructor. (' + e.getMessage() + ')');
        }

        try {
            // A configurable source gets the component's settings; everything
            // else takes the single-argument entry point.
            if (instance instanceof ConfigurableGraphSource && settings != null && !settings.isEmpty()) {
                // The component sends untyped values; convert once here so no
                // data source has to.
                return validated(
                    ((ConfigurableGraphSource) instance).getGraph(
                        recordId, GraphSettings.fromMap(settings)
                    ),
                    apexClassName
                );
            }
            if (instance instanceof GraphSource) {
                return validated(((GraphSource) instance).getGraph(recordId), apexClassName);
            }
            if (instance instanceof Callable) {
                Map<String, Object> args = new Map<String, Object>{ 'recordId' => recordId };
                if (settings != null) args.put('settings', settings);
                Object result = ((Callable) instance).call('getGraph', args);
                if (result instanceof GraphPayload) {
                    return validated((GraphPayload) result, apexClassName);
                }
                throw error('"' + apexClassName + '" returned ' +
                            (result == null ? 'null' : 'an unexpected type') +
                            ' from call(\'getGraph\'). It must return a GraphPayload.');
            }
        } catch (AuraHandledException e) {
            throw e;
        } catch (Exception e) {
            // Surface the customer's own failure with enough context to locate it.
            throw error('"' + apexClassName + '" threw ' + e.getTypeName() + ': ' + e.getMessage());
        }

        throw error('"' + apexClassName + '" must implement GraphSource (or System.Callable).');
    }

    /**
     * Resolve a class name across namespace boundaries.
     *
     * Type.forName(name) resolves against the calling code's namespace, which is
     * this package's - so a bare name alone would never find a subscriber's own
     * class. Every plausible namespace is tried and the first hit wins:
     *
     *   1. an explicit 'namespace.Class'
     *   2. this package's namespace, which is where built-in sources live
     *   3. the subscriber namespace, where customer classes live
     */
    private static Type resolve(String name) {
        if (name.contains('.')) {
            List<String> parts = name.split('\\.', 2);
            Type qualified = Type.forName(parts[0], parts[1]);
            if (qualified != null) return qualified;
        }

        Type local = Type.forName(name);
        if (local != null) return local;

        Type subscriber = Type.forName('', name);
        if (subscriber != null) return subscriber;

        return Type.forName(null, name);
    }

    private static GraphPayload validated(GraphPayload p, String className) {
        if (p == null) {
            throw error('"' + className + '" returned null. Return an empty GraphPayload instead ' +
                        'if there is nothing to draw.');
        }
        if (p.nodes == null) p.nodes = new List<GraphPayload.Node>();
        if (p.edges == null) p.edges = new List<GraphPayload.Edge>();
        if (p.options == null) p.options = new GraphPayload.Options();
        return p;
    }

    private static AuraHandledException error(String message) {
        AuraHandledException e = new AuraHandledException(message);
        e.setMessage(message); // otherwise the client only ever sees 'Script-thrown exception'
        return e;
    }
}
