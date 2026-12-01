/**
 * Deciding which nodes can be opened.
 *
 * This lives outside the renderer on purpose. relationshipGraph has no idea what
 * a Salesforce record is - it emits "this node was clicked" and stops there.
 * Knowing that some node ids are record ids is the panel's business, so it
 * lives here, next to the components that are Salesforce-aware.
 */

const RECORD_ID = /^[a-zA-Z0-9]{15}([a-zA-Z0-9]{3})?$/;

/** True when the id looks like a Salesforce record id rather than a synthetic node. */
export function isRecordId(value) {
    return typeof value === 'string' && RECORD_ID.test(value);
}

/**
 * Return a copy of the payload with node.actionable set.
 *
 * A copy, because results from a cacheable Apex method are frozen - mutating
 * them in place throws. The renderer reads `actionable` generically: it means
 * "this node has an action", not "this is a record".
 */
export function markActionable(payload) {
    if (!payload || !Array.isArray(payload.nodes)) return payload;
    const copy = JSON.parse(JSON.stringify(payload));
    copy.nodes.forEach((n) => {
        n.actionable = isRecordId(n.id);
    });
    return copy;
}
