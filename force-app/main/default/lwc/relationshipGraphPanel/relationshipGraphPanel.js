import { LightningElement, api, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { IsConsoleNavigation, openTab } from 'lightning/platformWorkspaceApi';
import getGraph from '@salesforce/apex/GraphService.getGraph';
import { isRecordId, markActionable } from 'c/graphNavigation';

/** App Builder hands booleans back as strings, and as undefined when untouched. */
function asBoolean(value, fallback) {
    if (value === undefined || value === null || value === '') return fallback;
    return value === true || value === 'true';
}

/**
 * The component an admin actually places on a page.
 *
 * It is told the name of an Apex class implementing GraphSource and nothing
 * else. It knows nothing about what that class queries - it asks for a payload
 * and hands it to the renderer.
 */
export default class RelationshipGraphPanel extends NavigationMixin(LightningElement) {
    @wire(IsConsoleNavigation) isConsole;
    @api apexClassName;
    @api cardTitle = 'Relationship Graph';
    @api layoutName = 'auto';
    @api height = 520;

    // Passed through to the data source. The built-in Account source reads all
    // four; a custom source reads whichever it recognises and ignores the rest.
    //
    // Left uninitialised because LWC rejects a public Boolean defaulting to
    // true - public booleans follow HTML attribute semantics, where absence
    // means false. App Builder supplies the defaults declared in the metadata,
    // and anything still undefined is resolved below.
    @api includeParent;
    @api depth;
    @api includeContacts;
    @api includeOpenOpportunities;
    @api maxNodes;

    graph;
    error;
    loading = false;

    _recordId;
    _connected = false;

    @api
    get recordId() {
        return this._recordId;
    }
    set recordId(value) {
        this._recordId = value;
        if (this._connected) this.load();
    }

    connectedCallback() {
        this._connected = true;
        this.load();
    }

    get hasGraph() {
        return !!this.graph && this.graph.nodes && this.graph.nodes.length > 0;
    }

    get isEmpty() {
        return !!this.graph && (!this.graph.nodes || this.graph.nodes.length === 0);
    }

    /**
     * The component's configuration, as the data source receives it. Booleans
     * are normalised because App Builder hands string values back for
     * properties the admin has never touched.
     */
    get settings() {
        return {
            includeParent: asBoolean(this.includeParent, true),
            includeContacts: asBoolean(this.includeContacts, true),
            includeOpenOpportunities: asBoolean(this.includeOpenOpportunities, false),
            depth: parseInt(this.depth, 10) || 3,
            maxNodes: parseInt(this.maxNodes, 10) || undefined
        };
    }

    get summary() {
        if (!this.graph) return '';
        const { nodes, edges, truncated, totalNodes } = this.graph;
        const base = `${nodes.length} nodes, ${edges.length} edges`;
        return truncated ? `${base} — showing the ${nodes.length} nearest of ${totalNodes}` : base;
    }

    /** Re-fetch on demand, e.g. after the underlying records change. */
    @api
    refresh() {
        this.load();
    }

    /**
     * Open the clicked record. In a Console app this opens a workspace tab so
     * the map itself is not replaced; anywhere else it is a normal navigation.
     * Nodes whose id is not a record id are ignored - they have nowhere to go.
     */
    handleNodeClick(event) {
        const node = event.detail;
        if (!node || !isRecordId(node.id)) return;

        if (this.isConsole) {
            openTab({ recordId: node.id, focus: true }).catch(() => this.openStandard(node.id));
        } else {
            this.openStandard(node.id);
        }
    }

    openStandard(recordId) {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId, actionName: 'view' }
        });
    }

    async load() {
        if (!this.apexClassName) {
            this.error = 'Set the "Apex class name" property on this component.';
            this.graph = undefined;
            return;
        }
        this.loading = true;
        this.error = undefined;
        try {
            const payload = await getGraph({
                apexClassName: this.apexClassName,
                recordId: this._recordId || null,
                settings: this.settings
            });
            this.graph = markActionable(payload);
        } catch (e) {
            this.error = e?.body?.message || e?.message || 'Could not load the graph.';
            this.graph = undefined;
        } finally {
            this.loading = false;
        }
    }
}
