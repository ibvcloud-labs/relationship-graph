/**
 * A graph ready to draw: what RelationshipGraph.build() returns and what the
 * component renders.
 *
 * Field names match the renderer's JSON contract exactly, so an @AuraEnabled
 * method can return one of these directly with no transformation step.
 *
 * You do not construct this yourself - build() assembles it from your rows, and
 * you return what it gives you. The node and edge collections are shaped for the
 * renderer rather than for Apex, so they are internal; what a data source can
 * read is whether the graph was trimmed:
 *
 *   GraphPayload payload = RelationshipGraph.build(rows);
 *   if (payload.truncated) {
 *       System.debug('Trimmed to fit, from ' + payload.totalNodes + ' nodes');
 *   }
 */
global class GraphPayload {

    /** The nodes to draw, in a stable order. */
    @AuraEnabled public List<Node> nodes = new List<Node>();

    /** The edges to draw. Every endpoint is guaranteed to exist in nodes. */
    @AuraEnabled public List<Edge> edges = new List<Edge>();

    /** Settings that apply to the graph as a whole. */
    @AuraEnabled public Options options = new Options();

    /**
     * True when the node limit was reached and some of the graph was left out.
     *
     * Use it to tell the user they are seeing part of the picture rather than
     * all of it - silently showing a subset is how people draw wrong
     * conclusions from a graph.
     */
    @AuraEnabled global Boolean truncated = false;

    /**
     * How many nodes there were before trimming, so you can say "100 of 340".
     * Equal to nodes.size() when nothing was trimmed.
     */
    @AuraEnabled global Integer totalNodes = 0;

    /** One thing in the graph. */
    public class Node {
        /** Matches the id of the GraphItem row it came from. */
        @AuraEnabled public String id;

        /** Text drawn on the node, derived from the record's Name if not supplied. */
        @AuraEnabled public String label;

        /** Grouping used for colour, derived from the SObject if not supplied. */
        @AuraEnabled public String type;
    }

    /** A line between two nodes. */
    public class Edge {
        /** Stable identifier, formed from the two endpoints. */
        @AuraEnabled public String id;

        /** Node the line starts from - the parent. */
        @AuraEnabled public String source;

        /** Node the line points to - the child. */
        @AuraEnabled public String target;

        /** Text drawn on the line, if the row supplied any. */
        @AuraEnabled public String label;

        /** 'dashed' draws a dashed line; anything else is solid. */
        @AuraEnabled public String style;
    }

    /** Settings that apply to the graph rather than to one node. */
    public class Options {
        /**
         * The node the graph is about. It gets a heavier border, anchors the
         * layout, and decides what is kept when the graph is trimmed.
         */
        @AuraEnabled public String focusNodeId;
    }
}
