import { LightningElement } from 'lwc';
import { MIXED_CRM, SIMPLE_TREE } from 'c/graphSamples';

/**
 * Drop-on-a-page demo. Exists so the package renders something the moment it
 * is installed, with no Apex and no configuration — a renderer that shows a
 * blank box until you hand-write JSON gets uninstalled.
 */
export default class RelationshipGraphDemo extends LightningElement {
    samples = [MIXED_CRM, SIMPLE_TREE];
    index = 0;
    selected;

    get graph() {
        return this.samples[this.index];
    }

    get selectedLabel() {
        return this.selected ? `${this.selected.label} (${this.selected.type})` : 'none';
    }

    handleNodeClick(event) {
        this.selected = event.detail;
    }

    handleNextSample() {
        this.index = (this.index + 1) % this.samples.length;
    }
}
