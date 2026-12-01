import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

import { MIXED_CRM, SIMPLE_TREE } from '../demo/main/default/lwc/graphSamples/graphSamples.js';
import { computeLayout } from '../force-app/main/default/lwc/graphLayout/graphLayout.js';
import { markActionable } from '../force-app/main/default/lwc/graphNavigation/graphNavigation.js';

function assertGraphReferencesExist(graph) {
    const ids = new Set(graph.nodes.map((node) => node.id));
    assert.equal(ids.size, graph.nodes.length, 'duplicate node IDs');
    for (const { source, target } of graph.edges) {
        assert.ok(ids.has(source), 'unknown edge source: ' + source);
        assert.ok(ids.has(target), 'unknown edge target: ' + target);
    }
}

test('README JSON example uses only existing nodes', () => {
    const readme = readFileSync(new URL('../README.md', import.meta.url), 'utf8');
    const match = readme.match(/\x60\x60\x60json\n([\s\S]*?)\n\x60\x60\x60/);
    assert.ok(match, 'missing JSON example');
    assertGraphReferencesExist(JSON.parse(match[1]));
});

for (const [name, graph] of Object.entries({ MIXED_CRM, SIMPLE_TREE })) {
    test(name + ' sample has valid references', () => assertGraphReferencesExist(graph));
    for (const layout of ['auto', 'force', 'layered', 'preset']) {
        test(name + ' gives finite, deterministic ' + layout + ' positions', () => {
            const options = { name: layout, focusId: graph.options?.focusNodeId };
            const first = computeLayout(graph, options);
            assert.deepEqual(first, computeLayout(graph, options));
            assert.equal(first.size, graph.nodes.length);

            for (const { id } of graph.nodes) {
                const position = first.get(id);
                assert.ok(Number.isFinite(position?.x) && Number.isFinite(position?.y), 'invalid position: ' + id);
            }
        });
    }
}

test('record navigation does not mutate the original payload', () => {
    const record = Object.freeze({ id: '001000000000001AAA' });
    const fixture = Object.freeze({ id: 'synthetic-account' });
    const payload = Object.freeze({ nodes: Object.freeze([record, fixture]), edges: [] });

    assert.deepEqual(markActionable(payload).nodes.map((node) => node.actionable), [true, false]);
    assert.ok(!('actionable' in record));
    assert.ok(!('actionable' in fixture));
});
