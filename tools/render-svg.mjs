/**
 * Render sample graphs to standalone SVG, for slides and listing assets.
 *
 * Uses the same graphLayout module the component uses, so the geometry is the
 * product's own rather than an illustration of it. Vector output, so it scales
 * to any size without blurring.
 *
 *   node tools/render-svg.mjs
 */
import { writeFileSync, mkdirSync } from 'fs';
import { computeLayout, layoutDefaults } from '../force-app/main/default/lwc/graphLayout/graphLayout.js';
import { MIXED_CRM, SIMPLE_TREE } from '../demo/main/default/lwc/graphSamples/graphSamples.js';

const W = layoutDefaults.nodeWidth;
const H = layoutDefaults.nodeHeight;
const PAD = 32;
const PALETTE = [
    { fill: '#EAF5FE', stroke: '#0176D3', text: '#032D60' },
    { fill: '#EBF7E6', stroke: '#2E844A', text: '#194E31' },
    { fill: '#FEF1E4', stroke: '#DD7A01', text: '#6B3A00' },
    { fill: '#F3E7FB', stroke: '#9050E9', text: '#3B1B69' },
    { fill: '#FEE9EA', stroke: '#EA001E', text: '#640103' },
    { fill: '#E4F5F4', stroke: '#0B827C', text: '#023A39' }
];

const esc = (s) =>
    String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const truncate = (s, m) => (String(s).length > m ? String(s).slice(0, m - 1) + '…' : String(s));

function colours(graph) {
    const map = new Map();
    graph.nodes.forEach((n) => {
        const t = n.type || 'default';
        if (!map.has(t)) map.set(t, PALETTE[map.size % PALETTE.length]);
    });
    return map;
}

function edgeGeometry(a, b) {
    const x1 = a.x + W / 2;
    const x2 = b.x + W / 2;
    const down = b.y >= a.y;
    const sign = down ? 1 : -1;
    const y1 = down ? a.y + H : a.y;
    const y2 = down ? b.y : b.y + H;
    const c = Math.max(Math.abs(y2 - y1) * 0.45, 30);
    const base = y2 - 9 * sign;
    return {
        d: `M ${x1} ${y1} C ${x1} ${y1 + c * sign}, ${x2} ${y2 - c * sign}, ${x2} ${y2}`,
        arrow: `${x2},${y2} ${x2 - 4.5},${base} ${x2 + 4.5},${base}`,
        mx: (x1 + x2) / 2,
        my: (y1 + y2) / 2
    };
}

function render(graph, layoutName) {
    const pos = computeLayout(graph, { name: layoutName, focusId: graph.options?.focusNodeId });
    const colour = colours(graph);

    const xs = [...pos.values()].map((p) => p.x);
    const ys = [...pos.values()].map((p) => p.y);
    const minX = Math.min(...xs) - PAD;
    const minY = Math.min(...ys) - PAD;
    const width = Math.max(...xs) + W + PAD - minX;
    const height = Math.max(...ys) + H + PAD - minY;

    const edges = graph.edges
        .filter((e) => pos.has(e.source) && pos.has(e.target))
        .map((e) => {
            const g = edgeGeometry(pos.get(e.source), pos.get(e.target));
            const dash = e.style === 'dashed' ? ' stroke-dasharray="6 4"' : '';
            const label = e.label
                ? `<text class="edge-label" x="${g.mx}" y="${g.my}">${esc(e.label)}</text>`
                : '';
            return `<path class="edge" d="${g.d}"${dash}/><polygon class="arrowhead" points="${g.arrow}"/>${label}`;
        })
        .join('\n    ');

    const nodes = graph.nodes
        .map((n) => {
            const p = pos.get(n.id);
            const c = colour.get(n.type || 'default') || PALETTE[0];
            const focus = n.id === graph.options?.focusNodeId;
            const type = n.type
                ? `<text class="node-type" x="14" y="41" fill="${c.stroke}">${esc(truncate(n.type, 16))}</text>`
                : '';
            return `<g transform="translate(${p.x}, ${p.y})">
      <rect width="${W}" height="${H}" rx="10" fill="${c.fill}" stroke="${c.stroke}" stroke-width="${focus ? 3 : 1.5}"/>
      <text class="node-label" x="14" y="24" fill="${c.text}">${esc(truncate(n.label || n.id, 20))}</text>
      ${type}
    </g>`;
        })
        .join('\n    ');

    return `<svg xmlns="http://www.w3.org/2000/svg" width="${Math.round(width)}" height="${Math.round(height)}" viewBox="${minX} ${minY} ${width} ${height}">
  <style>
    text { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; }
    .node-label { font-size: 13.5px; font-weight: 600; letter-spacing: -0.01em; dominant-baseline: middle; }
    .node-type { font-size: 9.5px; font-weight: 600; letter-spacing: 0.07em; text-transform: uppercase; opacity: 0.72; dominant-baseline: middle; }
    .edge { fill: none; stroke: #c9c7c5; stroke-width: 1.5; }
    .arrowhead { fill: #c9c7c5; }
    .edge-label { font-size: 10px; fill: #706e6b; text-anchor: middle; paint-order: stroke; stroke: #fff; stroke-width: 3.5px; dominant-baseline: middle; }
  </style>
  <rect x="${minX}" y="${minY}" width="${width}" height="${height}" fill="#ffffff"/>
  <g class="edges">
    ${edges}
  </g>
  <g class="nodes">
    ${nodes}
  </g>
</svg>
`;
}

mkdirSync('docs/images', { recursive: true });
const outputs = [
    ['docs/images/graph-hierarchy.svg', MIXED_CRM, 'layered'],
    ['docs/images/graph-network.svg', MIXED_CRM, 'force'],
    ['docs/images/graph-simple.svg', SIMPLE_TREE, 'layered']
];
for (const [path, graph, layout] of outputs) {
    const svg = render(graph, layout);
    writeFileSync(path, svg);
    console.log(`${path}  ${graph.nodes.length} nodes, ${layout}, ${svg.length} bytes`);
}
