import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { IsConsoleNavigation, openTab } from 'lightning/platformWorkspaceApi';
import getAccountGraph from '@salesforce/apex/RelationshipGraphDemo.getAccountGraph';
import { isRecordId, markActionable } from 'c/graphNavigation';

/** Survives navigating away to a record and coming back. */
const STORAGE_KEY = 'relationshipGraphLive.recordId';

/**
 * Live-data demo: pick an Account, render its hierarchy and contacts.
 *
 * The Apex returns GraphPayload, whose field names are the renderer's JSON
 * contract, so it is handed straight to <c-relationship-graph> with no mapping.
 *
 * Opening a record destroys this component - LWC keeps no state across
 * navigation - so the chosen Account is remembered in session storage and
 * restored on the way back, rather than making you pick it again.
 */
export default class RelationshipGraphLive extends NavigationMixin(LightningElement) {
    @wire(IsConsoleNavigation) isConsole;
    recordId;
    graph;
    error;
    loading = false;

    connectedCallback() {
        const saved = this.readSaved();
        if (saved) {
            this.recordId = saved;
            this.load();
        }
    }

    readSaved() {
        try {
            return sessionStorage.getItem(STORAGE_KEY);
        } catch (e) {
            return null; // storage can be unavailable; the picker still works
        }
    }

    writeSaved(value) {
        try {
            if (value) sessionStorage.setItem(STORAGE_KEY, value);
            else sessionStorage.removeItem(STORAGE_KEY);
        } catch (e) {
            // remembering the selection is a convenience, never a requirement
        }
    }

    get hasGraph() {
        return !!this.graph;
    }

    get summary() {
        if (!this.graph) return '';
        const { nodes, edges, truncated, totalNodes } = this.graph;
        const base = `${nodes.length} nodes, ${edges.length} edges`;
        return truncated ? `${base} — trimmed from ${totalNodes}` : base;
    }

    handleChange(event) {
        this.recordId = event.detail.recordId;
        this.writeSaved(this.recordId);
        this.error = undefined;
        if (this.recordId) {
            this.load();
        } else {
            this.graph = undefined;
        }
    }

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
        this.loading = true;
        try {
            this.graph = markActionable(await getAccountGraph({ recordId: this.recordId }));
        } catch (e) {
            this.error = e?.body?.message || e?.message || 'Could not load the graph.';
            this.graph = undefined;
        } finally {
            this.loading = false;
        }
    }
}
