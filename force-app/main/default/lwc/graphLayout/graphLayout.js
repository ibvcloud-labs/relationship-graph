/**
 * graphLayout — deterministic graph layout with no third-party dependencies.
 *
 * Two strategies, both pure functions: given nodes and edges, return positions.
 * Nothing here touches the DOM, the network, or any browser API, so the module
 * is testable standalone and carries no security-review surface.
 *
 * Determinism matters more than it looks: the same graph must produce the same
 * picture every time, or the map appears to reshuffle itself on every refresh.
 * Nothing below uses Math.random.
 */

const DEFAULTS = {
    nodeWidth: 168,
    nodeHeight: 56,
    rankSep: 124, // vertical gap between layers
    nodeSep: 32, // horizontal gap within a layer
    orderPasses: 6, // barycenter sweeps; quality plateaus around 4-8
    forceIterations: 320
};

/** Adjacency in both directions, plus de-duplicated neighbour lookup. */
function buildAdjacency(nodes, edges) {
    const out = new Map();
    const inc = new Map();
    const all = new Map();
    nodes.forEach((n) => {
        out.set(n.id, []);
        inc.set(n.id, []);
        all.set(n.id, []);
    });
    edges.forEach((e) => {
        if (!out.has(e.source) || !out.has(e.target) || e.source === e.target) return;
        out.get(e.source).push(e.target);
        inc.get(e.target).push(e.source);
        all.get(e.source).push(e.target);
        all.get(e.target).push(e.source);
    });
    return { out, inc, all };
}

/**
 * Assign every node to a layer.
 *
 * Roots are the caller's focus node, else all zero-in-degree nodes, else the
 * highest-degree node — that last case is what keeps a fully cyclic graph from
 * producing an empty layering.
 */
function assignRanks(nodes, adj, focusId) {
    const rank = new Map();
    const order = [];
    let roots;

    if (focusId && adj.out.has(focusId)) {
        roots = [focusId];
    } else {
        roots = nodes.filter((n) => adj.inc.get(n.id).length === 0).map((n) => n.id);
        if (roots.length === 0) {
            const best = nodes
                .slice()
                .sort((a, b) => adj.all.get(b.id).length - adj.all.get(a.id).length)[0];
            roots = best ? [best.id] : [];
        }
    }

    // BFS from the roots. Back edges in a cyclic graph simply don't re-rank an
    // already-visited node, which is the cheap equivalent of cycle-breaking.
    const queue = [];
    roots.forEach((id) => {
        rank.set(id, 0);
        queue.push(id);
    });

    while (queue.length) {
        const id = queue.shift();
        order.push(id);
        const r = rank.get(id);
        adj.out.get(id).forEach((next) => {
            if (!rank.has(next)) {
                rank.set(next, r + 1);
                queue.push(next);
            }
        });
    }

    // Anything unreached (disconnected component, or only reachable backwards)
    // gets pulled in next to a neighbour, or parked on layer 0.
    nodes.forEach((n) => {
        if (rank.has(n.id)) return;
        const neighbour = adj.all.get(n.id).find((m) => rank.has(m));
        rank.set(n.id, neighbour === undefined ? 0 : rank.get(neighbour) + 1);
        order.push(n.id);
    });

    return { rank, order };
}

/**
 * Reduce edge crossings by repeatedly moving each node toward the average
 * position of its neighbours in the adjacent layer (the barycenter heuristic).
 *
 * Crossing minimisation is NP-hard; this is the standard approximation and it
 * is the single biggest lever on whether a hierarchy looks readable.
 */
function orderWithinRanks(layers, adj, passes) {
    const indexOf = new Map();
    const reindex = () =>
        layers.forEach((layer) => layer.forEach((id, i) => indexOf.set(id, i)));
    reindex();

    const barycenter = (id, neighbours) => {
        const known = neighbours.filter((m) => indexOf.has(m)).map((m) => indexOf.get(m));
        if (!known.length) return indexOf.get(id);
        return known.reduce((a, b) => a + b, 0) / known.length;
    };

    for (let pass = 0; pass < passes; pass++) {
        const downward = pass % 2 === 0;
        const seq = downward
            ? layers.map((_, i) => i)
            : layers.map((_, i) => layers.length - 1 - i);

        seq.forEach((li) => {
            const layer = layers[li];
            const weights = new Map(
                layer.map((id) => [
                    id,
                    barycenter(id, downward ? adj.inc.get(id) : adj.out.get(id))
                ])
            );
            // Stable sort on a tie keeps the layout from jittering between passes.
            layer.sort((a, b) => {
                const d = weights.get(a) - weights.get(b);
                return d !== 0 ? d : indexOf.get(a) - indexOf.get(b);
            });
            reindex();
        });
    }
    return layers;
}

/** Layered ("hierarchical") layout — the right default for directed data. */
export function layeredLayout(nodes, edges, options = {}) {
    const o = { ...DEFAULTS, ...options };
    if (!nodes.length) return new Map();

    const adj = buildAdjacency(nodes, edges);
    const { rank, order } = assignRanks(nodes, adj, o.focusId);

    const maxRank = Math.max(...Array.from(rank.values()));
    const layers = Array.from({ length: maxRank + 1 }, () => []);
    order.forEach((id) => layers[rank.get(id)].push(id));

    orderWithinRanks(layers, adj, o.orderPasses);

    const step = o.nodeWidth + o.nodeSep;
    const widest = Math.max(...layers.map((l) => l.length));
    const positions = new Map();

    layers.forEach((layer, r) => {
        // Centre each layer against the widest one so the shape is symmetrical.
        const offset = ((widest - layer.length) * step) / 2;
        layer.forEach((id, i) => {
            positions.set(id, { x: offset + i * step, y: r * o.rankSep });
        });
    });

    return positions;
}

/**
 * Force-directed layout — spring attraction along edges, Coulomb repulsion
 * between every pair. O(n^2) per tick, which is irrelevant at the ~100 node
 * ceiling this component targets (100 nodes is 10k comparisons a tick).
 */
export function forceLayout(nodes, edges, options = {}) {
    const o = { ...DEFAULTS, ...options };
    const n = nodes.length;
    if (!n) return new Map();

    const area = n * 18000;
    const k = Math.sqrt(area / n); // ideal edge length
    const pos = new Map();

    // Deterministic seeding: an even circle, never Math.random.
    nodes.forEach((node, i) => {
        const a = (2 * Math.PI * i) / n;
        pos.set(node.id, { x: Math.cos(a) * k * 2.2, y: Math.sin(a) * k * 2.2 });
    });

    const ids = nodes.map((node) => node.id);
    const links = edges.filter((e) => pos.has(e.source) && pos.has(e.target) && e.source !== e.target);

    for (let iter = 0; iter < o.forceIterations; iter++) {
        const temp = k * (1 - iter / o.forceIterations); // cooling schedule
        const disp = new Map(ids.map((id) => [id, { x: 0, y: 0 }]));

        for (let i = 0; i < n; i++) {
            for (let j = i + 1; j < n; j++) {
                const a = pos.get(ids[i]);
                const b = pos.get(ids[j]);
                let dx = a.x - b.x;
                let dy = a.y - b.y;
                let d = Math.hypot(dx, dy);
                if (d < 0.01) {
                    // Deterministic nudge for coincident nodes.
                    dx = (i - j) * 0.01 || 0.01;
                    dy = 0.01;
                    d = Math.hypot(dx, dy);
                }
                const rep = (k * k) / d;
                const ux = (dx / d) * rep;
                const uy = (dy / d) * rep;
                disp.get(ids[i]).x += ux;
                disp.get(ids[i]).y += uy;
                disp.get(ids[j]).x -= ux;
                disp.get(ids[j]).y -= uy;
            }
        }

        links.forEach((e) => {
            const a = pos.get(e.source);
            const b = pos.get(e.target);
            const dx = a.x - b.x;
            const dy = a.y - b.y;
            const d = Math.hypot(dx, dy) || 0.01;
            const att = (d * d) / k;
            const ux = (dx / d) * att;
            const uy = (dy / d) * att;
            disp.get(e.source).x -= ux;
            disp.get(e.source).y -= uy;
            disp.get(e.target).x += ux;
            disp.get(e.target).y += uy;
        });

        ids.forEach((id) => {
            const d = disp.get(id);
            const len = Math.hypot(d.x, d.y) || 0.01;
            const p = pos.get(id);
            p.x += (d.x / len) * Math.min(len, temp);
            p.y += (d.y / len) * Math.min(len, temp);
        });
    }

    // Normalise into positive space so the caller never deals with negatives.
    const xs = ids.map((id) => pos.get(id).x);
    const ys = ids.map((id) => pos.get(id).y);
    const minX = Math.min(...xs);
    const minY = Math.min(...ys);
    const out = new Map();
    ids.forEach((id) => {
        const p = pos.get(id);
        out.set(id, { x: p.x - minX, y: p.y - minY });
    });
    return out;
}

/**
 * Pick a strategy. 'auto' uses layered when the data is meaningfully directed
 * and tree-ish, force otherwise.
 */
export function computeLayout(graph, options = {}) {
    const nodes = graph.nodes || [];
    const edges = graph.edges || [];
    const requested = options.name || graph.layout?.name || 'auto';

    if (requested === 'preset') {
        const positions = new Map();
        nodes.forEach((n, i) => positions.set(n.id, n.position || { x: i * 180, y: 0 }));
        return positions;
    }
    if (requested === 'force') return forceLayout(nodes, edges, options);
    if (requested === 'layered') return layeredLayout(nodes, edges, options);

    const density = nodes.length ? edges.length / nodes.length : 0;
    return density <= 1.6
        ? layeredLayout(nodes, edges, options)
        : forceLayout(nodes, edges, options);
}

export const layoutDefaults = DEFAULTS;
