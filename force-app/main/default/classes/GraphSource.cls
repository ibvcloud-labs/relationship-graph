/**
 * Implement this to feed the Relationship Graph from your own data.
 *
 * Your class is named on the component in Lightning App Builder; the package
 * instantiates it and calls getGraph(). Nothing else is required - no
 * JavaScript, no component of your own.
 *
 *   global with sharing class MyAccountGraph implements GraphSource {
 *       global GraphPayload getGraph(Id recordId) {
 *           List<GraphItem> rows = new List<GraphItem>();
 *           for (Account a : [SELECT Id, ParentId FROM Account
 *                             WHERE ParentId = :recordId WITH USER_MODE]) {
 *               rows.add(new GraphItem(a.Id, a.ParentId));
 *           }
 *           return RelationshipGraph.build(rows);
 *       }
 *   }
 *
 * Requirements: a no-argument constructor, and `global` so the packaged code
 * can reach it across the namespace boundary.
 *
 * recordId is the page's record when the component sits on a record page, and
 * null on an app or home page. Handle null if you support both.
 */
global interface GraphSource {
    GraphPayload getGraph(Id recordId);
}
