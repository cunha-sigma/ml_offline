---
description: Run the 3-scan consistency audit (internal / vs client docs / vs ml_serving) via the consistency-audit skill
---

Invoke the `consistency-audit` skill and follow it: three parallel read-only scans (internal coherence; claims vs. the client sources in `docs/batch_01/md`, `docs/batch_02/md/client_reports/`, `docs/batch_03/md/traffic_and_workload_metrics/` (+ `batch_03/data-samples/`), and `docs/batch_04/` (+ its `md/`) — `batch_02/md/testing/` (QA), `batch_03/md/contracts/` (Sigma/PM proposal), and `docs/batch_05/` (QA) are team-authored, never client fact; claims vs. the local ml_serving checkout — a sibling working copy outside this repo, real path recorded in session memory), then consolidate findings and present a fix plan for approval before editing anything.

Scope and exclusions are defined in the skill (docs/ sources, the frozen reports/ folder, and anything not listed as in-scope are out).
