import { LightningElement, api } from 'lwc';
import { FlowAttributeChangeEvent } from 'lightning/flowSupport';

const OPTIONS = [
    { label: 'No plan', value: '' },
    { label: 'Starter', value: 'MB-STR' },
    { label: 'Accelerate', value: 'MB-ACC' },
    { label: 'Ultimate', value: 'MB-ULT' },
    { label: 'Enterprise', value: 'MB-ENT' }
];

export default class MbLocationPlanPicker extends LightningElement {
    @api locations = [];
    options = OPTIONS;
    allPlan = '';
    plans = {};

    @api
    get locationPlans() {
        return Object.keys(this.plans).filter((k) => this.plans[k]).map((k) => `${k}:${this.plans[k]}`);
    }
    set locationPlans(value) {
        const next = {};
        (value || []).forEach((s) => {
            const [k, c] = String(s).split(':');
            if (k && c) next[k] = c;
        });
        this.plans = next;
    }

    get rows() {
        return (this.locations || []).map((l) => ({
            id: l.Id,
            name: l.Name,
            city: l.BillingCity || '',
            plan: this.plans[l.Id] || ''
        }));
    }

    handleAll(event) {
        this.allPlan = event.detail.value;
        const next = {};
        (this.locations || []).forEach((l) => { next[l.Id] = this.allPlan; });
        this.plans = next;
        this.notify();
    }

    handleRow(event) {
        this.plans = { ...this.plans, [event.target.dataset.id]: event.detail.value };
        this.notify();
    }

    notify() {
        this.dispatchEvent(new FlowAttributeChangeEvent('locationPlans', this.locationPlans));
    }
}
