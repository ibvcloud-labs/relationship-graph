/**
 * Development harness. Imports the SAME layout module the LWC uses, so the
 * geometry you see here is the geometry the component produces. Only the
 * rendering is re-implemented (the LWC renders through its own template).
 */
import { computeLayout, layoutDefaults } from '../force-app/main/default/lwc/graphLayout/graphLayout.js';
import { MIXED_CRM, SIMPLE_TREE } from '../demo/main/default/lwc/graphSamples/graphSamples.js';

const NS = 'http://www.w3.org/2000/svg';
const W = layoutDefaults.nodeWidth;
const H = layoutDefaults.nodeHeight;
const PALETTE = [
    { fill: '#EAF5FE', stroke: '#0176D3', text: '#032D60' },
    { fill: '#EBF7E6', stroke: '#2E844A', text: '#194E31' },
    { fill: '#FEF1E4', stroke: '#DD7A01', text: '#6B3A00' },
    { fill: '#F3E7FB', stroke: '#9050E9', text: '#3B1B69' },
    { fill: '#FEE9EA', stroke: '#EA001E', text: '#640103' },
    { fill: '#E4F5F4', stroke: '#0B827C', text: '#023A39' }
];

const svg = document.getElementById('svg');
const view = document.getElementById('view');
const gEdges = document.getElementById('edges');
const gNodes = document.getElementById('nodes');
const log = document.getElementById('log');

const samples = [MIXED_CRM, SIMPLE_TREE];
let sampleIdx = 0;
let graph = samples[0];
let layoutName = 'auto';
let positions = new Map();
let colours = new Map();
let tx = 0, ty = 0, k = 1;
let drag = null, pan = null, frame = null;

const el = (name, attrs = {}) => {
    const n = document.createElementNS(NS, name);
    for (const [key, v] of Object.entries(attrs)) n.setAttribute(key, v);
    return n;
};
const truncate = (s, m) => (String(s).length > m ? String(s).slice(0, m - 1) + '…' : String(s));

function assignColours() {
    colours = new Map();
    graph.nodes.forEach((n) => {
        const t = n.type || 'default';
        if (!colours.has(t)) colours.set(t, PALETTE[colours.size % PALETTE.length]);
    });
    const chips = [...colours.entries()].map(([type, colour]) => {
        const chip = document.createElement('span');
        chip.className = 'chip';

        const swatch = document.createElement('i');
        swatch.className = 'swatch';
        swatch.style.background = colour.fill;
        swatch.style.borderColor = colour.stroke;

        chip.append(swatch, document.createTextNode(type));
        return chip;
    });
    document.getElementById('legend').replaceChildren(...chips);
}

function edgePath(e) {
    const a = positions.get(e.source), b = positions.get(e.target);
    const x1 = a.x + W / 2, x2 = b.x + W / 2;
    const down = b.y >= a.y, sign = down ? 1 : -1;
    const y1 = down ? a.y + H : a.y;
    const y2 = down ? b.y : b.y + H;
    const c = Math.max(Math.abs(y2 - y1) * 0.45, 30);
    const base = y2 - 9 * sign;
    return {
        d: `M ${x1} ${y1} C ${x1} ${y1 + c * sign}, ${x2} ${y2 - c * sign}, ${x2} ${y2}`,
        arrow: `${x2},${y2} ${x2 - 4.5},${base} ${x2 + 4.5},${base}`,
        mx: (x1 + x2) / 2, my: (y1 + y2) / 2
    };
}

function draw() {
    gEdges.replaceChildren();
    gNodes.replaceChildren();

    graph.edges.forEach((e) => {
        if (!positions.has(e.source) || !positions.has(e.target)) return;
        const g = edgePath(e);
        gEdges.appendChild(el('path', {
            class: 'edge', d: g.d,
            style: `stroke-dasharray:${e.style === 'dashed' ? '6 4' : 'none'}`
        }));
        gEdges.appendChild(el('polygon', { class: 'arrowhead', points: g.arrow }));
        if (e.label) {
            const t = el('text', { class: 'edge-label', x: g.mx, y: g.my });
            t.textContent = e.label;
            gEdges.appendChild(t);
        }
    });

    graph.nodes.forEach((n) => {
        const p = positions.get(n.id);
        const c = colours.get(n.type || 'default') || PALETTE[0];
        const sel = n.id === graph.options?.focusNodeId;
        const g = el('g', { class: 'node', transform: `translate(${p.x}, ${p.y})`, 'data-id': n.id });
        g.appendChild(el('rect', {
            width: W, height: H, rx: 10,
            style: `fill:${c.fill};stroke:${c.stroke};stroke-width:${sel ? 3 : 1.5}`
        }));
        const label = el('text', { class: 'node-label', x: 14, y: 24, style: `fill:${c.text}` });
        label.textContent = truncate(n.label || n.id, 18);
        g.appendChild(label);
        if (n.type) {
            const ty2 = el('text', { class: 'node-type', x: 14, y: 41, style: `fill:${c.stroke}` });
            ty2.textContent = n.type;
            g.appendChild(ty2);
        }
        g.addEventListener('pointerdown', onNodeDown);
        gNodes.appendChild(g);
    });

    view.setAttribute('transform', `translate(${tx}, ${ty}) scale(${k})`);
    document.getElementById('zoom').textContent = Math.round(k * 100) + '%';
}

function applyTransform() {
    view.setAttribute('transform', `translate(${tx}, ${ty}) scale(${k})`);
    document.getElementById('zoom').textContent = Math.round(k * 100) + '%';
}

function relayout() {
    assignColours();
    positions = computeLayout(graph, { name: layoutName, focusId: graph.options?.focusNodeId });
    draw();
}

function fit(attempt = 0) {
    const box = svg.getBoundingClientRect();
    const pts = [...positions.values()];
    if (!pts.length) return;
    // The SVG can measure 0 wide on first paint; retry until it has real size.
    if (!box.width || !box.height) {
        if (attempt < 10) requestAnimationFrame(() => fit(attempt + 1));
        return;
    }
    const minX = Math.min(...pts.map((p) => p.x)), maxX = Math.max(...pts.map((p) => p.x)) + W;
    const minY = Math.min(...pts.map((p) => p.y)), maxY = Math.max(...pts.map((p) => p.y)) + H;
    const pad = 40;
    k = Math.max(0.2, Math.min(2.5, Math.min((box.width - pad * 2) / Math.max(maxX - minX, 1),
                                             (box.height - pad * 2) / Math.max(maxY - minY, 1))));
    tx = (box.width - (maxX - minX) * k) / 2 - minX * k;
    ty = (box.height - (maxY - minY) * k) / 2 - minY * k;
    applyTransform();
}

const toGraph = (cx, cy) => {
    const b = svg.getBoundingClientRect();
    return { x: (cx - b.left - tx) / k, y: (cy - b.top - ty) / k };
};

function onNodeDown(ev) {
    ev.stopPropagation();
    const id = ev.currentTarget.dataset.id;
    const p = toGraph(ev.clientX, ev.clientY);
    const at = positions.get(id);
    drag = { id, dx: p.x - at.x, dy: p.y - at.y, sx: ev.clientX, sy: ev.clientY, moved: false };
    ev.currentTarget.setPointerCapture?.(ev.pointerId);
}

svg.addEventListener('pointerdown', (ev) => { pan = { x: ev.clientX - tx, y: ev.clientY - ty }; });

svg.addEventListener('pointermove', (ev) => {
    if (drag) {
        if (Math.abs(ev.clientX - drag.sx) > 3 || Math.abs(ev.clientY - drag.sy) > 3) drag.moved = true;
        const p = toGraph(ev.clientX, ev.clientY);
        positions.set(drag.id, { x: p.x - drag.dx, y: p.y - drag.dy });
        if (!frame) frame = requestAnimationFrame(() => { frame = null; draw(); });
    } else if (pan) {
        tx = ev.clientX - pan.x; ty = ev.clientY - pan.y; applyTransform();
    }
});

function endPointer() {
    if (drag && !drag.moved) {
        const n = graph.nodes.find((x) => x.id === drag.id);
        log.textContent = 'nodeclick → ' + JSON.stringify(n);
    }
    drag = null; pan = null;
}
svg.addEventListener('pointerup', endPointer);
svg.addEventListener('pointerleave', endPointer);

svg.addEventListener('wheel', (ev) => {
    ev.preventDefault();
    const b = svg.getBoundingClientRect();
    const sx = ev.clientX - b.left, sy = ev.clientY - b.top;
    const gx = (sx - tx) / k, gy = (sy - ty) / k;
    k = Math.max(0.2, Math.min(2.5, k * (ev.deltaY < 0 ? 1.12 : 1 / 1.12)));
    tx = sx - gx * k; ty = sy - gy * k;
    applyTransform();
}, { passive: false });

document.getElementById('in').onclick = () => { k = Math.min(2.5, k * 1.2); applyTransform(); };
document.getElementById('out').onclick = () => { k = Math.max(0.2, k / 1.2); applyTransform(); };
document.getElementById('fit').onclick = () => fit(0);
document.getElementById('layout').onclick = () => {
    layoutName = layoutName === 'force' ? 'layered' : 'force';
    log.textContent = 'layout → ' + layoutName;
    relayout(); fit();
};
document.getElementById('sample').onclick = () => {
    sampleIdx = (sampleIdx + 1) % samples.length;
    graph = samples[sampleIdx];
    relayout(); fit();
};

relayout();
fit();

/**
 * Export the current graph as a standalone SVG, for slides and listing assets.
 * Vector rather than a screenshot, so it scales to any size without blurring.
 */
window.exportSvg = function exportSvg() {
    const live = document.getElementById('svg');
    const bbox = document.getElementById('view').getBBox();
    const pad = 28;
    const svg = live.cloneNode(true);
    svg.querySelectorAll('.grid').forEach((n) => n.remove());
    svg.querySelector('#view').removeAttribute('transform');
    svg.setAttribute('viewBox', `${bbox.x - pad} ${bbox.y - pad} ${bbox.width + pad * 2} ${bbox.height + pad * 2}`);
    svg.setAttribute('width', Math.round(bbox.width + pad * 2));
    svg.setAttribute('height', Math.round(bbox.height + pad * 2));
    svg.setAttribute('xmlns', 'http://www.w3.org/2000/svg');
    svg.removeAttribute('class');
    svg.removeAttribute('id');
    const css = Array.from(document.querySelectorAll('style')).map((s) => s.textContent).join('\n');
    const style = document.createElementNS('http://www.w3.org/2000/svg', 'style');
    style.textContent = css;
    svg.insertBefore(style, svg.firstChild);
    return svg.outerHTML;
};
