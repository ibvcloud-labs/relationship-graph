import { LightningElement, api } from 'lwc';
import { computeLayout, layoutDefaults } from 'c/graphLayout';

const NODE_W = layoutDefaults.nodeWidth;
const NODE_H = layoutDefaults.nodeHeight;
const MIN_ZOOM = 0.2;
const MAX_ZOOM = 2.5;
// Per wheel event, not per gesture. A trackpad emits a burst of events for one
// two-finger swipe, so the step compounds: at 1.12 a light flick reached 300%
// before the user could react. Keep this small and let the burst do the work.
const ZOOM_STEP = 1.05;
const ARROW_LEN = 9;
const ARROW_HALF = 4.5;
const DRAG_THRESHOLD = 3; // px of movement before a press stops counting as a click

/**
 * Palette applied by node "type". Types are arbitrary strings supplied in the
 * JSON, so colours are assigned by order of first appearance rather than being
 * hardcoded per object — that is what keeps the renderer object-agnostic.
 */
const PALETTE = [
    { fill: '#EAF5FE', stroke: '#0176D3', text: '#032D60' },
    { fill: '#EBF7E6', stroke: '#2E844A', text: '#194E31' },
    { fill: '#FEF1E4', stroke: '#DD7A01', text: '#6B3A00' },
    { fill: '#F3E7FB', stroke: '#9050E9', text: '#3B1B69' },
    { fill: '#FEE9EA', stroke: '#EA001E', text: '#640103' },
    { fill: '#E4F5F4', stroke: '#0B827C', text: '#023A39' }
];

export default class RelationshipGraph extends LightningElement {
    /** Layout chosen in App Builder. The toolbar toggle overrides it locally. */
    @api layoutName = 'auto';
    @api height = 560;

    _graph = { nodes: [], edges: [] };
    _positions = new Map();
    _typeColours = new Map();

    renderNodes = [];
    renderEdges = [];
    legend = [];
    errorMessage;

    // viewport
    tx = 0;
    ty = 0;
    k = 1;

    _drag = null;
    _pan = null;
    _frame = null;
    _wheelBound = false;
    // The legend category currently under the pointer. Everything else is dimmed
    // while it is set, so one category can be picked out of a crowded graph.
    _dimType = null;
    _layoutOverride;
    _resizeObserver = null;
    _everFitted = false;

    /** JSON in — accepts a parsed object or a raw string. */
    @api
    get graph() {
        return this._graph;
    }
    set graph(value) {
        this.load(value);
    }

    @api
    setGraph(value) {
        this.load(value);
    }

    @api
    relayout(name) {
        if (name) this._layoutOverride = name;
        this.runLayout();
        this.fit();
    }

    /** What the layout actually runs as: the toggle if used, else the property. */
    get activeLayout() {
        return this._layoutOverride || this.layoutName;
    }

    @api
    fit() {
        this.fitView(0);
    }

    /**
     * Zoom/pan so the whole graph is visible.
     *
     * The container can still measure 0x0 on the first paint (App Builder
     * panels, collapsed tabs, the initial render), which would otherwise clamp
     * the zoom to its minimum and park the graph off-screen. Retry on the next
     * frame until it has real dimensions.
     */
    fitView(attempt) {
        const svg = this.template.querySelector('svg');
        if (!svg || !this.renderNodes.length) return;
        const box = svg.getBoundingClientRect();
        if (!box.width || !box.height) {
            if (attempt < 10) requestAnimationFrame(() => this.fitView(attempt + 1));
            return;
        }

        const xs = this.renderNodes.map((n) => n.x);
        const ys = this.renderNodes.map((n) => n.y);
        const minX = Math.min(...xs);
        const maxX = Math.max(...xs) + NODE_W;
        const minY = Math.min(...ys);
        const maxY = Math.max(...ys) + NODE_H;

        const pad = 40;
        const k = Math.min(
            (box.width - pad * 2) / Math.max(maxX - minX, 1),
            (box.height - pad * 2) / Math.max(maxY - minY, 1)
        );
        this.k = Math.max(MIN_ZOOM, Math.min(MAX_ZOOM, k));
        this.tx = (box.width - (maxX - minX) * this.k) / 2 - minX * this.k;
        this.ty = (box.height - (maxY - minY) * this.k) / 2 - minY * this.k;
    }

    load(value) {
        this.errorMessage = undefined;
        try {
            const parsed = typeof value === 'string' ? JSON.parse(value) : value;
            this.validate(parsed);
            this._graph = parsed;
            this.runLayout();
            // Defer fit until the SVG has real dimensions to measure against.
            requestAnimationFrame(() => this.fitView(0));
        } catch (e) {
            // Fail loudly and specifically — a blank canvas is the worst
            // possible error message for a renderer that accepts arbitrary JSON.
            this.errorMessage = e.message;
            this.renderNodes = [];
            this.renderEdges = [];
        }
    }

    validate(g) {
        if (!g || typeof g !== 'object') throw new Error('Graph must be an object.');
        if (!Array.isArray(g.nodes)) throw new Error('Graph.nodes must be an array.');
        if (!Array.isArray(g.edges)) throw new Error('Graph.edges must be an array.');

        const ids = new Set();
        g.nodes.forEach((n, i) => {
            if (!n || n.id === undefined || n.id === null || n.id === '')
                throw new Error(`Node at index ${i} is missing an "id".`);
            if (ids.has(n.id)) throw new Error(`Duplicate node id "${n.id}".`);
            ids.add(n.id);
        });
        g.edges.forEach((e, i) => {
            if (!ids.has(e.source))
                throw new Error(`Edge ${e.id ?? i} references unknown source "${e.source}".`);
            if (!ids.has(e.target))
                throw new Error(`Edge ${e.id ?? i} references unknown target "${e.target}".`);
        });
    }

    runLayout() {
        const { nodes = [] } = this._graph;

        this._typeColours = new Map();
        nodes.forEach((n) => {
            const t = n.type || 'default';
            if (!this._typeColours.has(t)) {
                this._typeColours.set(t, PALETTE[this._typeColours.size % PALETTE.length]);
            }
        });
        this.legend = Array.from(this._typeColours.entries()).map(([type, c]) => ({
            type,
            style: `background:${c.fill};border-color:${c.stroke}`
        }));

        this._positions = computeLayout(this._graph, {
            name: this.activeLayout,
            focusId: this._graph.options?.focusNodeId
        });
        this.project();
    }

    /** Turn model + positions into flat primitives the template can bind to. */
    project() {
        const { nodes = [], edges = [] } = this._graph;
        const focusId = this._graph.options?.focusNodeId;

        this.renderNodes = nodes.map((n) => {
            const p = this._positions.get(n.id) || { x: 0, y: 0 };
            const c = this._typeColours.get(n.type || 'default') || PALETTE[0];
            const selected = n.id === focusId;
            return {
                id: n.id,
                x: p.x,
                y: p.y,
                // Kept on the projected node so legend hover can recompute the
                // class without re-running the whole projection.
                type: n.type || 'default',
                actionable: !!n.actionable,
                nodeClass: this.nodeClassFor(n.actionable, n.type),
                transform: `translate(${p.x}, ${p.y})`,
                label: this.truncate(n.label || n.id, 18),
                title: `${n.label || n.id}${n.type ? ` (${n.type})` : ''}`,
                rectStyle: `fill:${c.fill};stroke:${c.stroke};stroke-width:${selected ? 3 : 1.5}`,
                textStyle: `fill:${c.text}`,
                typeLabel: n.type ? this.truncate(n.type, 14) : '',
                typeStyle: `fill:${c.stroke}`
            };
        });

        this.renderEdges = edges
            .filter((e) => this._positions.has(e.source) && this._positions.has(e.target))
            .map((e, i) => {
                const geo = this.edgeGeometry(e);
                return {
                    id: e.id ?? `${e.source}->${e.target}-${i}`,
                    d: geo.d,
                    arrow: geo.arrow,
                    style: `stroke-dasharray:${e.style === 'dashed' ? '6 4' : 'none'}`,
                    label: e.label || '',
                    hasLabel: !!e.label,
                    labelX: geo.midX,
                    labelY: geo.midY
                };
            });
    }

    /**
     * Cubic bezier between the facing edges of the two boxes, plus an explicit
     * arrowhead polygon.
     *
     * The arrowhead is computed rather than drawn with an SVG <marker>: LWC
     * templates reject camelCase SVG attributes such as refX/markerWidth, so a
     * marker definition will not compile. Trimming to the box border also means
     * the arrow is visible instead of hidden underneath the target node.
     */
    edgeGeometry(e) {
        const a = this._positions.get(e.source);
        const b = this._positions.get(e.target);
        const x1 = a.x + NODE_W / 2;
        const x2 = b.x + NODE_W / 2;
        const down = b.y >= a.y;
        const sign = down ? 1 : -1;

        const y1 = down ? a.y + NODE_H : a.y;
        const y2 = down ? b.y : b.y + NODE_H;
        const c = Math.max(Math.abs(y2 - y1) * 0.45, 30);

        const tip = y2;
        const base = y2 - ARROW_LEN * sign;
        return {
            d: `M ${x1} ${y1} C ${x1} ${y1 + c * sign}, ${x2} ${y2 - c * sign}, ${x2} ${tip}`,
            arrow: `${x2},${tip} ${x2 - ARROW_HALF},${base} ${x2 + ARROW_HALF},${base}`,
            midX: (x1 + x2) / 2,
            midY: (y1 + y2) / 2
        };
    }

    truncate(s, max) {
        const str = String(s);
        return str.length > max ? `${str.slice(0, max - 1)}…` : str;
    }

    get viewTransform() {
        return `translate(${this.tx}, ${this.ty}) scale(${this.k})`;
    }

    get containerStyle() {
        return `height:${this.height}px`;
    }

    get hasGraph() {
        return this.renderNodes.length > 0;
    }

    get zoomLabel() {
        return `${Math.round(this.k * 100)}%`;
    }

    // ---- interaction -------------------------------------------------------

    renderedCallback() {
        if (this._wheelBound) return;
        const svg = this.template.querySelector('svg');
        if (!svg) return;
        this._wheelBound = true;
        // Bound imperatively so preventDefault works — declarative listeners are
        // registered as passive and cannot stop the page from scrolling.
        svg.addEventListener('wheel', this.handleWheel.bind(this), { passive: false });

        if (typeof ResizeObserver === 'undefined') return;
        this._resizeObserver = new ResizeObserver(() => {
            const box = svg.getBoundingClientRect();
            if (!box.width || !box.height || this._everFitted) return;
            this._everFitted = true;
            this.fitView(0);
        });
        this._resizeObserver.observe(svg);
    }

    disconnectedCallback() {
        this._resizeObserver?.disconnect();
        if (this._frame) cancelAnimationFrame(this._frame);
    }

    toGraphCoords(clientX, clientY) {
        const box = this.template.querySelector('svg').getBoundingClientRect();
        return {
            x: (clientX - box.left - this.tx) / this.k,
            y: (clientY - box.top - this.ty) / this.k
        };
    }

    handleNodePointerDown(event) {
        event.stopPropagation();
        const id = event.currentTarget.dataset.id;
        const p = this.toGraphCoords(event.clientX, event.clientY);
        const at = this._positions.get(id);
        this._drag = {
            id,
            dx: p.x - at.x,
            dy: p.y - at.y,
            startX: event.clientX,
            startY: event.clientY,
            moved: false
        };
        event.currentTarget.setPointerCapture?.(event.pointerId);
    }

    handlePointerDown(event) {
        this._pan = { x: event.clientX - this.tx, y: event.clientY - this.ty };
    }

    handlePointerMove(event) {
        if (this._drag) {
            if (
                Math.abs(event.clientX - this._drag.startX) > DRAG_THRESHOLD ||
                Math.abs(event.clientY - this._drag.startY) > DRAG_THRESHOLD
            ) {
                this._drag.moved = true;
            }
            const p = this.toGraphCoords(event.clientX, event.clientY);
            this._positions.set(this._drag.id, {
                x: p.x - this._drag.dx,
                y: p.y - this._drag.dy
            });
            this.schedule();
        } else if (this._pan) {
            this.tx = event.clientX - this._pan.x;
            this.ty = event.clientY - this._pan.y;
        }
    }

    handlePointerUp() {
        if (this._drag && !this._drag.moved) {
            this.dispatchNodeClick(this._drag.id);
        }
        this._drag = null;
        this._pan = null;
    }

    /** Coalesce drag repaints to one per animation frame. */
    schedule() {
        if (this._frame) return;
        this._frame = requestAnimationFrame(() => {
            this._frame = null;
            this.project();
        });
    }

    handleWheel(event) {
        event.preventDefault();
        const box = event.currentTarget.getBoundingClientRect();
        const sx = event.clientX - box.left;
        const sy = event.clientY - box.top;
        const gx = (sx - this.tx) / this.k;
        const gy = (sy - this.ty) / this.k;

        const next = this.k * (event.deltaY < 0 ? ZOOM_STEP : 1 / ZOOM_STEP);
        this.k = Math.max(MIN_ZOOM, Math.min(MAX_ZOOM, next));
        // Keep the point under the cursor pinned while zooming.
        this.tx = sx - gx * this.k;
        this.ty = sy - gy * this.k;
    }

    dispatchNodeClick(id) {
        const node = (this._graph.nodes || []).find((n) => n.id === id);
        this.dispatchEvent(new CustomEvent('nodeclick', { detail: node }));
    }

    /**
     * 'actionable' is generic - it means the host has something to do with this
     * node, not that it is a Salesforce record.
     */
    nodeClassFor(actionable, type) {
        const base = actionable ? 'node node--actionable' : 'node';
        const dimmed = this._dimType && (type || 'default') !== this._dimType;
        return dimmed ? `${base} node--dim` : base;
    }

    /** Re-derive only the node classes, leaving positions and edges untouched. */
    refreshDim() {
        this.renderNodes = this.renderNodes.map((n) => ({
            ...n,
            nodeClass: this.nodeClassFor(n.actionable, n.type)
        }));
    }

    handleLegendEnter(event) {
        this._dimType = event.currentTarget.dataset.type;
        this.refreshDim();
    }

    handleLegendLeave() {
        this._dimType = null;
        this.refreshDim();
    }

    handleZoomIn() {
        this.k = Math.min(MAX_ZOOM, this.k * 1.2);
    }
    handleZoomOut() {
        this.k = Math.max(MIN_ZOOM, this.k / 1.2);
    }
    handleFit() {
        this.fit();
    }
    handleToggleLayout() {
        this._layoutOverride = this.activeLayout === 'force' ? 'layered' : 'force';
        this.runLayout();
        this.fit();
    }
}
