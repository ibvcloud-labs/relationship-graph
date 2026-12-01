/**
 * Raised when graph input cannot be made sense of - a null list of rows, or a
 * row with no id.
 *
 * Messages name the offending row so the cause is findable:
 * "Item at index 3 is missing an id."
 *
 * Catch it if your data source builds rows from data you do not control:
 *
 *   try {
 *       return RelationshipGraph.build(rows);
 *   } catch (GraphException e) {
 *       return RelationshipGraph.build(new List<GraphItem>());  // draw nothing
 *   }
 */
global class GraphException extends Exception {}
