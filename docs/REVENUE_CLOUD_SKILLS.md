# Revenue Cloud skills library – how we use it on Mindbody

Source: [SalesforceLabs/revenue-cloud-foundations](https://github.com/SalesforceLabs/revenue-cloud-foundations)
(Apache-2.0, checked at commit `829375a`, 10 Dec 2026). Skills are Markdown guides under `.cursor/skills/`;
they reference files elsewhere in that repo, so read them in a full clone:

```bash
git clone --depth 1 https://github.com/SalesforceLabs/revenue-cloud-foundations ../revenue-cloud-foundations
```

Then point the agent at `../revenue-cloud-foundations/AGENTS.md` and `.cursor/skills/README.md`.

## Which skill for which Mindbody area

| Mindbody area (this repo) | Skill(s) to read first |
|---|---|
| Catalog, bundles, tiers (`force-app`, `MB_Build_Data.json`) | `product-catalog-modeling`, `revenue-cloud-data-model` |
| CML rules, recommendations (`cml/`) | `constraint-models` |
| Pricing procedure V4, FX, volume/term/frequency (`deploy/pricing-v*`) | `pricing-setup`, `pricing-procedures`, `pricing-wiring`, `expression-sets` |
| Decision tables (pricing, qualification, rates) | `decision-tables` |
| Context definition and tags (`reference/RLM_SalesTransactionContext`) | `context-service` |
| Quote line editor, ramps, approvals | `transaction-line-editor`, `ramped-quotes`, `advanced-approvals` |
| Billing arrangements, schedules, invoices (MR-121, MR-162) | `billing-setup`, `billing-operations` |
| SMS, Payments, Marketplace usage and rating | `usage-consumption`, `rate-management` |
| Collections and dunning (`deploy/collections`, `deploy/dunning-reminder`) | `collections`, `dro-plans` |
| Amend, renew, assets (MR-122) | `asset-lifecycle-changes`, `renewal-asset-creation` |
| Quote document, e-sign | `document-generation` |
| Demo prep | `qb-demo-script` (pattern only) |
| Any build or runtime error | `troubleshooting` (start with `pricing-and-rating-errors.md`) |

## Rules adopted from the library

These match failures we hit in QA:

1. **Decision tables are caches.** After any change to price book entries, rate card entries, price book rate cards,
   adjustment tiers or qualification rows, refresh the tables that read that object and check again.
   A stale `Rate_Card_Entries_2` broke SMS rating on 9–10 Dec. Check with `sh:dt_freshness`
   (`sh:dt_freshness_refresh` refreshes the stale ones).
2. **Do not read a zero overage amount as "nothing to bill".** The stock `Create_Liable_Summary_v4` bills overage as 0 for
   assets with no commitment. Patch it with `sh:liable_dpe_patch` (dry run) / `sh:liable_dpe_patch_apply`.
3. **Rate card entries:** an Active entry takes limited changes; deactivate-and-replace needs a decision table refresh;
   the entry's selling model must match the quote line's (SMS moved to Term Monthly on 9 Dec).
4. **Usage policies:** every product usage resource needs a Product Usage Resource Policy for each selling model it is
   sold on, or activation leaves blank binding policies and Create Empty Summaries fails with
   "UsageAccumulationPeriod parameter is invalid" for every account in the batch.
5. **Context definitions:** never edit a `__stdctx` definition; extend it. Custom names need `__c`.
6. **Pricing procedures:** don't change an active procedure to experiment; make a new version.

## Scripts added from the library

| Script | What it does | Changes the org? |
|---|---|---|
| `scripts/usage/dt_freshness.sh` | Lists every Active decision table whose source object changed after its last sync | No (`dt_freshness_refresh` queues refreshes) |
| `scripts/usage/liable_dpe_patch.sh` | Ports `tasks/rlm_patch_liable_summary_dpe.py`: fixes the overage expression in `Create_Liable_Summary_v4` | Only via `liable_dpe_patch_apply` |

Run them like any other usage script, for example `inputs[path]=sh:dt_freshness`.
