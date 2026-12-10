---
theme: default
title: "CI/CD Design — team briefing"
author: Rodrigo Cunha
transition: slide-left
paginate: true
---

<!--
FORMAT: one slide per `---`. On-screen = low text; HTML comments =
speaker notes. Source of truth: cicd_briefing.md in this folder —
notes reference its sections (A1…D4). No client/vendor names.
-->

# CI/CD Design
## their way, our way, and the gitflow

**Rodrigo Cunha** — team discussion · 2026-12-10

<!--
- ~1 min. Scope: CI/CD for the WHOLE project — ML repos are the worked
  examples because they're my home ground; the decisions apply to every
  repo.
- Client prefers CodePipeline (preference, not mandate), shared
  their Terraform example, and is provisioning the GitHub connection on
  our AWS accounts now.
- Two decisions today: the CI/CD system (their way vs GitHub Actions) and
  gitflow (branches / tags / hybrid). I bring recommendations — to be
  challenged. Detail: cicd_briefing.md.
-->

---
layout: center
---

# Part 1 · How the client does it

**Client facts** — everything in this part comes from their docs and the Terraform example they shared

---

## The client's stack

<div class="h-7"></div>

```mermaid {scale: 0.55}
flowchart LR
  subgraph TRIG["trigger path"]
    direction LR
    GH["GitHub repo"] -->|"push event"| CC["CodeConnections"]
    CC -->|"trigger + clone"| CP["CodePipeline"]
  end
  subgraph STAGES["pipeline stages"]
direction TB
    SRC["Source"] --> TST["Test<br/>(CodeBuild)"]
    TST --> BLD["Build<br/>(CodeBuild)"]
    BLD --> APR["Approve<br/>(human, prod)"]
    APR --> DEP["Deploy<br/>(CLI steps in CodeBuild)"]
  end
  TRIG --> STAGES
  STAGES <-->|"wheels"| REG["CodeArtifact"]
  STAGES -.->|"artifact zips"| S3[("S3 bucket")]
```

<div class="h-5"></div>

- **CodePipeline is a state machine; CodeBuild is the only thing that computes**
- stages hand each other zips in S3 — no magic in between

<!--
- One-liner per box (A1 table): CodeConnections = GitHub App, no
  tokens; CodePipeline = orchestrator, does no work itself; CodeBuild =
  container running shell from a buildspec; CodeArtifact = the wheel
  registry (published versions can never be overwritten); Secrets
  Manager for Databricks creds.
-->

<style>
.mermaid { display: flex; justify-content: center; }
</style>

---

## How they use it

<div class="h-10"></div>

| Env | Auto-start | Approval |
|---|---|---|
| dev | push to `main` | no |
| stg | push to `release/sprint-*` | no |
| prod | push to `release/sprint-*` | **yes** |

<div class="h-10"></div>

- same pipeline ×3 — separate tfvars + Terraform state per env
- **immutable versions · deploy pinned, never "latest" · fail fast · buildspecs baked into the infra repo**
- promotion = pushing a release **branch** (not a tag): one push → stg deploys, prod parks at approval

<!--
- The 5-line lookup table in their root main.tf IS their promotion
  model — envs differ only in trigger + approval.
- Disciplines worth copying regardless of CI/CD system (A2 table): a
  published version can never be overwritten; what deploys is an exact
  version, never a mutable name; inputs validated before anything is
  built; an app repo cannot change its own build steps — that's
  centralized in the infra repo.
- Gitflow (A3): stabilize by cherry-picking onto the release branch,
  main keeps moving, merge back after. Hold that thought for Part D.
-->

---
layout: center
---

# Part 2 · Our CI/CD on their pattern

**Our proposal** — their machinery and rules, applied to our repos and targets

---

## One prod run, end to end — their shape, our targets

<div class="h-8"></div>

```mermaid {scale: 0.55}
sequenceDiagram
  participant GH as GitHub
  participant CP as CodePipeline
  participant CB as CodeBuild
  participant REG as CodeArtifact
  participant H as Approver
  participant TGT as Databricks / MWAA

  GH->>CP: push to release/sprint-*
  CP->>CB: Test + Build
  CB->>CB: make ci — validate, fail fast
  CB->>REG: publish wheel, immutable version
  CP->>H: parks at Approve
  H-->>CP: approve
  CP->>CB: Deploy action
  CB->>REG: resolve the pinned version
  CB->>TGT: bundle deploy / DAG sync
  Note over CP: fail anywhere → nothing downstream runs
```

<!--
- Walk it once; this exact shape is what we'd instantiate per repo —
  their shape, drawn with our targets.
- Deploy is CLI steps in CodeBuild: bundle deploy to Databricks, DAG
  sync to the MWAA bucket. Prod resolves the already-published version;
  it never rebuilds.
-->

---

## Our project on their rules

<div class="h-8"></div>

| Pipeline | Trigger | Stages |
|---|---|---|
| `dev-frodo` | `main` | Source → BuildTest → PublishDev → BundleDeploy → Smoke |
| `stg-frodo` | release branch | Source → BuildTest → PublishRelease → BundleDeploy → Smoke |
| `prod-frodo` | release branch | Source → ResolveVersion → **Approve** → BundleDeploy |
| `*-gandalf` | same pattern | BuildTest → [**Approve** prod] → DagSync → ImportCheck |
| `ml_serving` | — | PR checks only; releases = git tags (Go library) |
| `cicd-infra` | per env | plan → **Approve** → apply |

<div class="h-3"></div>

CI/CD moves **code** — models move through the ML deployment jobs, never a pipeline

<!--
- B1 scope: wheels → CodeArtifact, bundles → Databricks, DAGs → MWAA
  bucket. Models + rollout config are published to S3 by frodo's
  deployment jobs; the serving lib consumes them directly — CI/CD never
  touches a model.
- Wheel versioning (B3): dev publishes dev-versions; stg publishes the
  release version ONCE; prod only resolves it — our equivalent of their
  deploy-pinned discipline.
- gandalf's BuildTest = full make ci: lint, types, unit tests,
  DAG-parse test; after sync, MWAA reports import errors (ImportCheck).
- ml_serving needs no pipeline at all — it's a library, Go modules
  resolve git tags.
-->

---

## Two building blocks — and one fact

<div class="h-8"></div>

| | PR check | Pipeline |
|---|---|---|
| Runs | every PR push, in parallel | merge/release push, queued |
| Does | `make ci` — no side effects | publish, deploy |
| Permissions | read + report | deploy-grade roles |

<div class="h-8"></div>

- PRs never run pipelines: unreviewed code must not touch deploy credentials
- **No native CodePipeline action for Databricks / CodeArtifact / MWAA** → every step of ours is a CLI in a CodeBuild container
- → **CodePipeline and GitHub Actions would run the exact same shell steps — capabilities are equal by construction**

<!--
- Provenance if asked: pipelines-on-push-only is their example verbatim
  (no PR trigger anywhere in it); the PR-check building block is OUR
  addition — their example doesn't cover PR validation at all.
- Same `make ci` runs in both blocks — PR gate proves the code, the
  pipeline re-proves it on the merged result and is then allowed side
  effects.
- B6 is the hinge of the whole talk: CodePipeline's native deploy
  machinery is for long-running container services — nothing we ship
  is one. So the CodePipeline-vs-Actions decision is NOT about capability.
-->

---

## The rule that keeps us portable

<div class="h-8"></div>

- **repos own logic** — every CI step is a make target in the repo it tests
  (`make ci`, `make wheel`, `make bundle-deploy ENV=…`)
- **the infra repo owns shape** — buildspecs/workflows are thin shells calling them
- everything runs locally · shared pipeline code rarely changes · **switching CI/CD system later = rewriting shells, not logic**

<!--
- This is our standing convention regardless of today's outcome.
- It also neutralizes most of the "pipeline logic lives far from the
  code" pain of the house pattern: day-to-day changes are Makefile
  changes in the repo; only stage-shape changes touch the infra repo.
-->

---
layout: center
---

# Part 3 · The alternative: GitHub Actions

**Our analysis** — same steps, different shell; what it buys and what it costs

---

## The alternative: Actions on CodeBuild runners

<div class="h-8"></div>

```yaml
# .github/workflows/deploy.yml — in frodo itself
on: {push: {branches: [main, "release/sprint-*"]}}
jobs:
  ci:
    runs-on: codebuild-frodo-${{ github.run_id }}-…
    steps: [checkout, make ci]
  deploy:
    needs: ci
    environment: prod        # = required reviewers gate
    steps: [checkout, make publish bundle-deploy smoke]
```

<div class="h-8"></div>

- workflows live **in each repo**; jobs run on ephemeral CodeBuild runners **inside the client's AWS** — same compute, network, billing
- **the one unknown: is Actions enabled on their GitHub instance?** — already asked, answer pending

<!--
- Not Actions-on-GitHub-cloud: GitHub asks AWS, CodeBuild spins an
  ephemeral runner per job in the client account. Supported for GHES.
- Same make targets — compare with the pipeline slide: different shell,
  identical steps.
- The unknown doubles as a signal: if other client teams already use
  Actions, this path is within their world; if not, we'd be the only
  team on a bespoke setup. Question is with the client now.
-->

---

## Trade-offs → recommendation

<div class="h-5"></div>

| Axis | House pattern | Actions on CodeBuild |
|---|---|---|
| Step capabilities | equal | equal |
| Pipeline shape lives in | infra repo (Terraform PR) | the repo itself (same PR as code) |
| PR dev experience | status check, logs in AWS console | checks + logs inline in the PR |
| Template sharing | shared TF module (rigid) | reusable workflows (overridable) |
| Post-handover operability | **their muscle memory** | bespoke to our lane |
| Preconditions left | none (connection in motion) | Actions on GHES — **unconfirmed** |

<div class="h-4"></div>

> **Recommendation: house pattern.** Zero capability gap; bounded DX cost;
> the people supporting this for years get a system they already run.
> Revisit only if Actions turns out to be an established path in their org.

<!--
- What Actions buys (C4): inline PR feedback, pipeline changes reviewed
  with the code, one place instead of two, flexible templates.
- What it costs: a setup no other client team operates, an unconfirmed
  GHES capability, divergence from the stated preference, handover
  burden shifts to our documentation.
- DX cost partly recovered: CodeBuild Reports gives test/coverage
  dashboards; make targets run locally.
-->

---
layout: center
---

# Part 4 · The GitFlow

**Decision to make** — their branches, our tags, or both

---

## Option 1 · Release branches (their way)

<div class="h-7"></div>

```mermaid {scale: 0.7}
gitGraph
  commit
  branch "release/sprint-12"
  checkout "release/sprint-12"
  commit id: "cut → stg+prod"
  checkout main
  commit id: "main moves on"
  checkout "release/sprint-12"
  commit id: "stg fix"
  checkout main
  merge "release/sprint-12" id: "merge back"
```

<div class="h-4"></div>

- promotion = **push the branch**; stabilize by cherry-picking onto it; merge back after

<!--
- This is exactly what the client does (Part 1).
- Branches = a PLACE for fixes while main moves — their real reason.
- The debt: merge-back must happen, or the fixes regress next sprint.
-->

<style>
.mermaid { display: flex; justify-content: center; }
</style>

---

## Option 2 · Release tags (our earlier lean)

<div class="h-7"></div>

```mermaid {scale: 0.7}
gitGraph
  commit
  commit tag: "v1.4.0 → stg+prod"
  commit
  commit tag: "v1.5.0"
```

<div class="h-4"></div>

- promotion = **tag a commit on `main`**; one linear history; the version *is* the tag

<!--
- A release is one immutable, named commit — perfect audit trail, wheel
  version derives from the tag.
- The weakness: no place to stabilize/hotfix independently of main's
  head — under pressure you'd improvise a branch anyway.
- ml_serving must tag regardless: Go modules resolve versions from tags.
-->

<style>
.mermaid { display: flex; justify-content: center; }
</style>

---

## Option 3 · Hybrid — branches trigger, tags record

<div class="h-7"></div>

```mermaid {scale: 0.7}
gitGraph
  commit
  branch "release/sprint-12"
  checkout "release/sprint-12"
  commit id: "cut → stg+prod" tag: "frodo-v1.4.0"
  checkout main
  commit id: "main moves on"
  checkout "release/sprint-12"
  commit id: "stg fix" tag: "frodo-v1.4.1"
  checkout main
  merge "release/sprint-12" id: "merge back"
```

<div class="h-4"></div>

- their branches drive the pipelines **untouched**; the stg publish step **tags the commit** with the version it published

<!--
- From the client's point of view, nothing changes — tags are an
  addition to their pattern, not a change.
- Gets both: the stabilization story of branches AND the immutable
  audit + version derivation of tags.
-->

<style>
.mermaid { display: flex; justify-content: center; }
</style>

---

## GitFlow: the comparison

<div class="h-7"></div>

| | 1 · Branches only | 2 · Tags only | **3 · Hybrid** |
|---|---|---|---|
| stabilization / hotfix place | ✅ | ❌ | ✅ |
| "what exactly is in prod" | lookup needed | ✅ tag | ✅ tag |
| wheel version derivation | extra plumbing | ✅ | ✅ |
| house alignment | ✅ | ❌ | ✅ (+ addition) |

<div class="h-4"></div>

> **Recommendation: hybrid** — their branches trigger, our tags record
> (stamped by the stg publish step). Cost: one merge-back guard.

<!--
- The one debt options 1 and 3 share: merge-back must be policed — a PR
  check asserts the previous release branch is merged back before a new
  cut. We build that, like everything else here.
- ml_serving tags natively anyway (Go modules), so options 2/3 keep the
  repos consistent.
-->

---

## What we settle today

<div class="h-8"></div>

1. **CI/CD system** — house pattern (CodePipeline) as default: objections?
2. **GitFlow** — hybrid as proposed?

<div class="h-4"></div>

- already in motion: client asked whether Actions is enabled (and used) on their GitHub — answer pending, closes that question either way

<!--
- Two decisions, nothing else.
- If 1 lands on house pattern, build order is already sketched
  (scratch/cicd_codepipeline_plan.md §8): foundations → PR checks →
  generalized modules → dev-frodo pipeline end-to-end as the proof —
  which doubles as the roadmap Phase-1 exit proof.
-->
