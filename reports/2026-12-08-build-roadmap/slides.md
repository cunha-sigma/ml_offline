---
theme: default
title: "ML Lane Roadmap — ML Platform"
author: Rodrigo Cunha
transition: slide-left
paginate: true
---

<!--
FORMAT: one slide per `---`. Bullets/bold = ON-SCREEN content (low text).
HTML comments = SPEAKER NOTES (Slidev presenter notes), invisible to the
audience. No client/vendor names on-screen. Source of truth: roadmap/
(01_current_state, 02_workstreams, 03_phases, 04_databricks_alternative),
snapshot 2026-11-19.
-->

# ML Lane Roadmap
## ML platform — from design to first live model

**Rodrigo Cunha** — Principal ML Engineer<br>
Custom Bidding Agent · ML Lane · 2026-11

<!--
- ~30s. Design phase is done; this is the plan to BUILD it.
- Full detail lives in the repo's roadmap/ folder — this is the summary.
- Durations are rough planning ranges, not commitments.
-->

---

## Where we are today

<div class="h-8"></div>

<div class="grid grid-cols-3 gap-4">

<div class="border border-gray-400 rounded-lg p-4">
  <div class="font-bold">Design</div>
  <div class="text-3xl mt-2">✅</div>
  <div class="text-sm mt-2">ML lane design complete and reviewed<br>+ the two code repos fully specified</div>
</div>

<div class="border border-gray-400 rounded-lg p-4">
  <div class="font-bold">Serving library</div>
  <div class="text-3xl mt-2">✅</div>
  <div class="text-sm mt-2">cross-lane work list delivered<br>scores, shadow, rollout config, decision logs</div>
</div>

<div class="border border-gray-400 rounded-lg p-4">
  <div class="font-bold">DAG repo</div>
  <div class="text-3xl mt-2">✅</div>
  <div class="text-sm mt-2">framework ready<br>pipelines arrive per model next</div>
</div>

<div class="border border-gray-400 rounded-lg p-4">
  <div class="font-bold">Workload repo</div>
  <div class="text-3xl mt-2">✅</div>
  <div class="text-sm mt-2">framework ready, proven end to end locally<br>domain workloads arrive next</div>
</div>

<div class="border border-gray-400 rounded-lg p-4">
  <div class="font-bold">CI/CD & infrastructure</div>
  <div class="text-3xl mt-2">🔧</div>
  <div class="text-sm mt-2">in progress — evaluating alignment with your practices vs proposing an alternative that benefits the project</div>
</div>

<div class="border border-gray-400 rounded-lg p-4">
  <div class="font-bold">Data access</div>
  <div class="text-3xl mt-2">⏳</div>
  <div class="text-sm mt-2">datasets named, mechanism open<br>blocks EDA at scale</div>
</div>

</div>

<!--
- Design: the full ML-lane design (platform + both code repos),
  reviewed — don't mention internal doc numbering or the audits
  (internal LLM-assisted consistency checks, not formal audits).
- Serving: the serving lib shipped the whole agreed work list — shadow
  scorer, full decision record with hot values, config read from S3.
- DAG + workload repos: frameworks built and tested — config merge,
  stage machinery, CLI, smoke stage proven locally; what remains is
  per-model pipelines and domain workloads, which is roadmap work.
- CI/CD: their CodePipeline docs + example received, GitHub connection
  being provisioned by them; evaluating their-way vs our-way (Actions
  on CodeBuild hybrid) — decision pending one confirmation.
- Data access: today's meeting topic — policy is cleared (prod data
  sharable to dev), the mechanism is what we're here to discuss.
-->

---

## What the roadmap will build

<div class="h-5"></div>

```mermaid {scale: 0.8}
flowchart LR
  INF["Infrastructure + CI/CD<br/>(in progress)"] --> WKL["Workloads<br/>ETL · labels · features ·<br/>training · ingest · monitoring"]
  FRM["Frameworks<br/>DAG repo + workload repo<br/>(built)"] --> WKL
  WKL --> DAGS["Pipelines<br/>one DAG per pipeline"]
  WKL --> DEP["Deployment jobs<br/>register · readout"]
  DAGS --> LAUNCH["First live model"]
  DEP --> LAUNCH
  SRV["Serving library<br/>(built)"] --> LAUNCH
  EDA["EDA & model exploration"] -. thresholds, volumes,<br/>policy values .-> WKL
  style SRV fill:#16A34A,color:#fff
  style FRM fill:#16A34A,color:#fff
  style INF fill:#D97706,color:#fff
```

<div class="h-2"></div>

- Green is **done**, amber is **in progress**; the rest is ahead of us
- **EDA will run in parallel** — its outputs are config values, not code; it starts when data access lands
- The serving side is already built — on ONNX, the industry-standard model format

<!--
- Both frameworks are built and tested: config merge + stage machinery
  on the DAG side; CLI, stage base, schemas, smoke stage proven
  locally on the workload side. What remains is content: domain
  workloads, per-model pipelines, deployment-job steps.
- Infrastructure + CI/CD merged into one amber node: the client's
  pattern docs are in hand, the GitHub connection is being provisioned
  by them, Terraform approach settled (their way); the CI decision is
  the one open piece.
- EDA is the parallel track: label volumes, baseline conversion rates,
  gate thresholds, bake times — all deferred to EDA by design; data
  access (today's topic) is its gate.
- Deployment jobs: the two standing jobs writing artifacts + rollout
  config; serving reads both straight from S3.
- ONNX, only if asked: the runtime's repo had a 3-week outage
  (restored Dec 8, no official explanation yet); zero runtime impact
  on us, artifacts verified and backed up, version frozen until a
  postmortem, contingencies documented. Lead with "managed
  supply-chain risk", not with the incident.
-->

---

## Six phases

<div class="h-8"></div>

```mermaid {scale: 0.75}
flowchart LR
  P0["<b>0 · Gates & repos</b><br/>1–2 wk"] --> P1["<b>1 · Foundations</b><br/>infra · frameworks · CI<br/>3–5 wk"]
  P1 --> P2["<b>2 · Data backbone</b><br/>ETL · labels<br/>3–5 wk"]
  P2 --> P3["<b>3 · Features & training</b><br/>to a registered model<br/>4–6 wk"]
  P3 --> P4["<b>4 · Deploy & monitor</b><br/>rollout machinery<br/>3–5 wk"]
  P4 --> P5["<b>5 · E2E & launch</b><br/>3–4 wk + calendar"]
  ACCESS(["data access lands"]) -.-> EDA2["EDA track<br/>(parallel)"]
  EDA2 -.-> P3
  EDA2 -.-> P4
```

<div class="h-2"></div>

<div class="text-center text-xl">

**≈ 17–27 engineering weeks** · plus launch calendar time

</div>

<!--
- Phase 0 is mostly external: client answers + repo creation + the
  IaC and stack decisions.
- Each phase has an exit proof (next slide).
- The ranges assume current team capacity and the parallelism drawn.
- EDA starts the moment access lands, whenever that is.
-->

---

## Each phase proves something

<div class="h-8"></div>

| Phase | Exit proof |
|---|---|
| **1 · Foundations** | one trivial stage runs end to end: DAG → submitted run → pinned wheel |
| **2 · Data backbone** | labels table populated, reconciling against the source rollups |
| **3 · Features & training** | a registered, parity-checked model from real data, hot features live |
| **4 · Deploy & monitor** | a version flows fleet load → shadow in dev, readout tables filling |
| **5 · E2E & launch** | first champion serving; shadow → canary on live traffic |

<!--
- Not milestones for reporting — each proof de-risks the next phase.
- Phase 1's proof sounds small but it validates the whole execution
  model: Airflow chaining single-task runs on a versioned wheel.
- Phase 4's proof exercises the rollout machinery without touching
  live bids.
-->

---

## The critical path

<div class="h-12"></div>

```mermaid {scale: 0.9}
flowchart LR
  subgraph EXT["external"]
    DA["data access"]
  end
  DA --> E["EDA"] --> TH["thresholds &<br/>policy values"] --> L["launch"]
  E --> W2["workloads"]
  INF2["infra"] --> W2
  F2["frameworks"] --> W2
  W2 --> D2["DAGs"] --> L
  style DA fill:#D97706,color:#fff
```

<div class="h-2"></div>

<div class="text-center text-xl">

the highest-leverage action now: **land data access**

</div>

<!--
- Two chains: the external one (data access → EDA → the values every
  gate and policy needs) and the internal one (infra → … → DAGs).
- The internal chain is ours to pace; the external one is not — hence
  the ask. Everything EDA-gated can be built with placeholder values,
  but launch criteria need the real ones.
-->

---

## What we need now

<div class="h-4"></div>

<div class="grid grid-cols-2 gap-6">

<div class="border-2 border-amber-600 rounded-lg p-4">
  <div class="font-bold">1 · Data access</div>
  <div class="text-sm mt-2">the transfer mechanism for the curated datasets — heads the critical path</div>
</div>

<div class="border-2 border-amber-600 rounded-lg p-4">
  <div class="font-bold">2 · Databricks access</div>
  <div class="text-sm mt-2">the platform is decided — now we need the workspace: environments provisioned, our identities in, account topology agreed</div>
</div>

<div class="border border-gray-400 rounded-lg p-4">
  <div class="font-bold">3 · Build on the foundations</div>
  <div class="text-sm mt-2">frameworks are ready — next: CI/CD, infrastructure provisioning, then domain workloads and per-model pipelines</div>
</div>

<div class="border border-gray-400 rounded-lg p-4">
  <div class="font-bold">4 · ONNX Runtime — de-escalated</div>
  <div class="text-sm mt-2">the engine's repo is back online · artifacts backed up and verified · staying on the current version until the incident is explained</div>
</div>

</div>

<!--
- 1 is the ask to push hardest — everything EDA-gated waits on it,
  and once data lands we compute baseline conversion rates ourselves.
- 2: Databricks is confirmed by the client — the ask shifted from
  "decide" to "provision": dev workspace, our identities/permissions,
  and the account topology proposal (their norm: prod separate).
- 3: frameworks (both repos) are built and proven locally; what
  remains is CI/CD (CodePipeline-vs-Actions-hybrid decision — one
  confirmation pending, connection already being provisioned by
  them), infrastructure as code (their Terraform pattern), then the
  domain workloads and pipelines per the phased plan.
- 4: repo restored Dec 8 after ~3 weeks, no official explanation yet.
  Zero runtime impact throughout; artifacts archived + cross-verified
  during the outage; version frozen at 1.30.0 until a postmortem;
  contingencies documented (vendored source build primary; Tract
  tested and not viable today). Tone: managed supply-chain risk,
  handled — not an alarm.
-->
