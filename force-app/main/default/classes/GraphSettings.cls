/**
 * Settings that shape what a data source returns.
 *
 * An administrator sets these on the component in Lightning App Builder, so the
 * same data source can produce different graphs on different pages without
 * anyone editing Apex.
 *
 * What a data source can read is deliberately universal: depth, whether to
 * include the record's parent, and how many nodes to draw. Settings that only
 * mean something to the built-in account source stay internal to the package,
 * so this contract says nothing about Accounts.
 *
 * Every field is null until set. Null means "the administrator did not choose",
 * not "off" - so read them through the *Or accessors, which let you supply the
 * default your source considers sensible:
 *
 *   global GraphPayload getGraph(Id recordId, GraphSettings settings) {
 *       Integer depth = settings.depthOr(3);
 *       if (settings.includeContactsOr(true)) { ... }
 *   }
 */
global class GraphSettings {

    /**
     * How many levels of children to walk below the focus record.
     *
     * A hierarchy grows quickly with depth, so this is the setting that most
     * affects how much a graph shows and how long it takes to build.
     */
    global Integer depth;

    /**
     * Whether to include one level above the focus record, so the graph shows
     * what the record belongs to as well as what belongs to it.
     */
    global Boolean includeParent;

    /**
     * Whether to include the people related to the records in the graph.
     */
    public Boolean includeContacts;

    /**
     * Whether to include open opportunities, labelled with their stage.
     */
    public Boolean includeOpenOpportunities;

    /**
     * Largest number of nodes to draw. Null leaves it to the data source.
     *
     * The renderer is designed around roughly a hundred nodes, which is about
     * as many as anyone can read on one screen. Higher values are allowed and
     * will be honoured, but they are untested territory: expect layouts to grow
     * crowded and edges hard to follow well before any technical limit is
     * reached. Raise it when you genuinely need the whole picture, and treat
     * legibility rather than performance as the thing that breaks first.
     *
     *   settings.maxNodes = 250;   // wider view, harder to read
     */
    global Integer maxNodes;

    /** Settings with nothing chosen: every data source default applies. */
    global GraphSettings() {}

    /** depth, or your fallback when the administrator left it unset. */
    global Integer depthOr(Integer fallback) {
        return depth == null ? fallback : depth;
    }

    /** includeParent, or your fallback when unset. */
    global Boolean includeParentOr(Boolean fallback) {
        return includeParent == null ? fallback : includeParent;
    }

    /** includeContacts, or your fallback when unset. */
    public Boolean includeContactsOr(Boolean fallback) {
        return includeContacts == null ? fallback : includeContacts;
    }

    /** includeOpenOpportunities, or your fallback when unset. */
    public Boolean includeOpenOpportunitiesOr(Boolean fallback) {
        return includeOpenOpportunities == null ? fallback : includeOpenOpportunities;
    }

    /** maxNodes, or your fallback when unset. */
    global Integer maxNodesOr(Integer fallback) {
        return maxNodes == null ? fallback : maxNodes;
    }

    /**
     * Build settings from the values the component sends.
     *
     * They cross from JavaScript untyped, so a number can arrive as Decimal,
     * Integer or String, and a boolean as either a Boolean or the string
     * 'true'. Converting once here keeps that out of every data source.
     * Anything unreadable is left null so the source's own fallback applies
     * rather than an exception reaching the page.
     */
    public static GraphSettings fromMap(Map<String, Object> values) {
        GraphSettings settings = new GraphSettings();
        if (values == null) return settings;

        settings.depth = toInteger(values.get('depth'));
        settings.maxNodes = toInteger(values.get('maxNodes'));
        settings.includeParent = toBoolean(values.get('includeParent'));
        settings.includeContacts = toBoolean(values.get('includeContacts'));
        settings.includeOpenOpportunities = toBoolean(values.get('includeOpenOpportunities'));
        return settings;
    }

    private static Boolean toBoolean(Object value) {
        if (value instanceof Boolean) return (Boolean) value;
        if (value instanceof String) {
            String text = String.valueOf(value);
            if (text.equalsIgnoreCase('true')) return true;
            if (text.equalsIgnoreCase('false')) return false;
        }
        return null;
    }

    private static Integer toInteger(Object value) {
        if (value instanceof Integer) return (Integer) value;
        if (value instanceof Decimal) return ((Decimal) value).intValue();
        if (value instanceof String) {
            try {
                return Integer.valueOf(String.valueOf(value));
            } catch (Exception e) {
                return null;
            }
        }
        return null;
    }
}
