# Project CI/CD — the client's way, the alternative, and the gitflow

> Scope: the **whole project's** CI/CD. The ML repos (frodo, gandalf,
> ml_serving) are the worked examples throughout because they're the
> presenter's home ground — the decisions apply to every repo.

> Team briefing, 2026-12-10. Companion to the deck (`slides.md`) — this file
> carries the detail, the slides only support the talk.
> Deep dives: `research/aws_cicd_stack_primer.md` (the stack),
> `scratch/cicd_codepipeline_plan.md` (full plan incl. IAM + build order),
> `scratch/terraform_example_walkthrough.md` (their example, file by file).

**The situation in three lines.** The client prefers AWS CodePipeline (stated
as a preference, not a mandate) and shared a Terraform example of their house
pattern; they are provisioning the GitHub connection on our AWS accounts now.
We must decide (1) whether to build our CI/CD their way or on GitHub Actions,
and (2) which release gitflow to adopt. Both come with a recommendation below
— to challenge, not to rubber-stamp.

---

## Part A — How the client does CI/CD

### A1. The stack

| Service | Role | One-liner |
|---|---|---|
| **CodeConnections** | GitHub ↔ AWS bridge | an installed GitHub App that lets AWS clone repos and receive push events — no tokens, no deploy keys |
| **CodePipeline** | orchestrator | sequences stages, moves artifacts between them via S3, holds approvals; does no work itself |
| **CodeBuild** | the worker | runs a container executing shell commands from a `buildspec.yml`; every real step happens here |
| **CodeArtifact** | package registry | pip-style index — where our wheels go; published versions can never be overwritten |
| **S3** | artifact bus | pipeline artifacts travel as zips in a bucket |
| **Secrets Manager / IAM** | auth | builds run under IAM service roles; non-AWS creds (Databricks) come from Secrets Manager |

How they compose on one push:

```mermaid
flowchart LR
  GH["GitHub repo"] -->|"push event"| CC["CodeConnections"]
  CC -->|trigger + clone| CP["CodePipeline"]
  subgraph STAGES["pipeline stages"]
    SRC["Source"] --> TST["Test<br/>(CodeBuild)"] --> BLD["Build<br/>(CodeBuild)"]
    BLD --> APR["Approve<br/>(human, prod)"] --> DEP["Deploy<br/>(CLI steps in CodeBuild)"]
  end
  CP --- STAGES
  BLD <--> REG["CodeArtifact"]
  SRC -.->|artifact zips| S3[("S3 bucket")]
  BLD -.-> S3
```

The mental model that explains everything else: **CodePipeline is a state
machine; CodeBuild is the only thing that computes.** Stages hand each other
zips in S3; there is no magic in between.

### A2. How they actually use it (from their Terraform example)

One pipeline shape, instantiated once per environment with its own Terraform
state; environments differ only in *what triggers them* and *whether a human
gates them*:

| Env | Auto-start trigger | Manual approval before deploy |
|---|---|---|
| dev | push to `main` | no |
| stg | push to `release/sprint-*` branches | no |
| prod | push to `release/sprint-*` branches | **yes** |

One prod execution, end to end (their shape, drawn with our targets):

```mermaid
sequenceDiagram
  participant GH as GitHub
  participant CP as CodePipeline
  participant CB as CodeBuild
  participant REG as CodeArtifact
  participant H as Approver
  participant TGT as Databricks / MWAA

  GH->>CP: push to release/sprint-*
  CP->>CB: Test + Build actions
  CB->>CB: make ci — validate, fail fast
  CB->>REG: publish wheel, immutable version
  CP->>H: execution parks at Approve
  H-->>CP: approve
  CP->>CB: Deploy action
  CB->>REG: resolve the pinned version
  CB->>TGT: bundle deploy / DAG sync
  Note over CP: fail anywhere → run fails,<br/>nothing downstream executes
```

Their disciplines — the part worth copying regardless of tooling:

| Discipline | Meaning |
|---|---|
| **Immutable versions** | a published artifact version can never be overwritten or repointed |
| **Deploy pinned** | what deploys is an exact version, never a mutable name like "latest" |
| **Fail fast** | inputs validated *before* anything is built |
| **Pipeline logic centralized** | buildspecs are baked into the Terraform infra repo — an app repo cannot change its own build steps |
| **Per-env instantiation** | same code, three tfvars files, three separate states |
| **Everything heavy is an input** | IAM roles, buckets, runtime infra pre-exist; the CI/CD Terraform only wires delivery |

### A3. Their gitflow: release branches

Promotion is a **branch push**, not a tag: cutting `release/sprint-N` from
`main` triggers stg (deploys immediately) and prod (parks at approval) in one
action. Fixes found on stg are cherry-picked onto the release branch — `main`
keeps moving meanwhile — and must be merged back afterwards:

```mermaid
gitGraph
  commit id: "feature work"
  commit id: "more work"
  branch "release/sprint-12"
  checkout "release/sprint-12"
  commit id: "cut → stg + prod park"
  checkout main
  commit id: "next sprint starts"
  checkout "release/sprint-12"
  commit id: "stg fix (cherry-pick)"
  checkout main
  merge "release/sprint-12" id: "merge-back duty"
```

---

## Part B — Our project framed on their rules

### B1. What CI/CD ships — and what it doesn't

| Shipped by CI/CD (code) | Shipped elsewhere (artifacts) |
|---|---|
| frodo wheel → CodeArtifact | **models + rollout config** → published to S3 by frodo's deployment jobs; serving lib consumes directly |
| frodo bundle → Databricks | hot features → the hot-feature DAG |
| gandalf DAGs → MWAA S3 bucket | serving-side canary/rollback → in-lib, driven by rollout config |

CI/CD moves **code**; models move through the ML deployment jobs. The two
never share a pipeline.

### B2. The full pipeline inventory

| Pipeline | Trigger | Stages |
|---|---|---|
| `dev-frodo` | push `main` | Source → BuildTest → PublishDev → BundleDeploy(dev) → SmokeRun |
| `stg-frodo` | push release branch | Source → BuildTest → PublishRelease → BundleDeploy(stg) → SmokeRun |
| `prod-frodo` | push release branch | Source → ResolveVersion → **Approve** → BundleDeploy(prod) |
| `dev/stg/prod-gandalf` | same pattern | Source → BuildTest → [**Approve** prod] → DagSync(env) → ImportCheck |
| `ml_serving` | — | PR checks only; releases are git tags (Go modules resolve from GitHub — nothing to deploy, it's a library) |
| `cicd-infra` | per env | Source → `terraform plan` → **Approve (every env)** → `terraform apply` |

### B3. Worked examples

**frodo** (workload repo — wheel + Databricks bundle):

```mermaid
flowchart LR
  S[Source] --> T["BuildTest<br/>make ci"]
  T --> P["Publish<br/>make publish ENV=…"]
  P --> D["BundleDeploy<br/>make bundle-deploy ENV=…"]
  D --> K["SmokeRun<br/>make smoke ENV=…"]
```

Wheel versioning — how we keep "deploy exactly what was validated" inside
their rebuild-per-env pattern:

| Pipeline | Publishes | Version |
|---|---|---|
| dev | CodeArtifact `dev` repo | `X.Y.Z.devN+<sha>` |
| stg | CodeArtifact `release` repo | `X.Y.Z` — published **once**, here |
| prod | nothing — **resolves** `X.Y.Z` from the release repo | deploys the exact artifact stg validated |

This mirrors their deploy-pinned discipline: prod never rebuilds, it pins.

**gandalf** (DAG repo — MWAA sync):

```mermaid
flowchart LR
  S[Source] --> T["BuildTest<br/>make ci — lint, types,<br/>unit tests, DAG-parse test"]
  T --> Y["DagSync<br/>aws s3 sync dags/ → MWAA bucket"]
  Y --> C["ImportCheck<br/>MWAA reports import errors"]
```

### B4. PR checks are not pipelines

Two building blocks, deliberately separate:

| | PR check | Pipeline |
|---|---|---|
| Runs | every PR push, **in parallel** | every merge/release push, queued |
| Does | `make ci` only — no side effects | side effects: publish, deploy |
| Permissions | read + report | deploy-grade roles |
| Reports | native pass/fail check on the PR | console + notifications |

Why PRs must not run the real pipeline: unreviewed code would publish
artifacts and deploy to dev with deploy-grade credentials; queued pipelines
would serialize PR feedback; and the pipeline's deploy half is meaningless
pre-merge. **The validation logic is identical in both** — the same `make ci`
runs in the PR check and as the pipeline's first action.

### B5. The rule that keeps us portable

**Repos own logic; the infra repo owns shape.** Every CI step, under any
CI/CD system, is a `make` target living in the repo it tests (`make ci`,
`make wheel`, `make bundle-deploy ENV=…`). Buildspecs and workflows are thin
shells that call them. Consequences: everything runs locally, the shared
pipeline code rarely changes, and switching CI/CD system later means rewriting
shells, not logic.

### B6. One fact that frames the whole decision

CodePipeline has **no native integration** for Databricks, CodeArtifact
publishing, or MWAA. Every step we need is a CLI command inside a CodeBuild
container — the only genuinely CodePipeline-native deploy machinery is for
long-running container services, which nothing we ship is. So for our repos,
**CodePipeline and GitHub Actions would run the exact same shell steps**; capabilities are
equal by construction, and the decision is about everything *around* the
steps.

---

## Part C — The GitHub Actions alternative

### C1. What it would be

Not Actions-on-GitHub-cloud: **Actions workflows running on CodeBuild-hosted
runners**. Workflow files live in each repo; when a job starts, GitHub asks
AWS, and CodeBuild spins up an ephemeral runner container *inside the
client's AWS account* (`runs-on: codebuild-<project>-…`). Compute, billing,
network access (Databricks, MWAA, CodeArtifact) — all stay in their AWS,
same as CodeBuild under CodePipeline.

- Supported for GitHub Enterprise Server.
- **The one unknown: is Actions enabled on the client's GitHub instance?**
  That answer is also a signal — if other teams already use Actions, the
  alternative is within the client's world; if not, we'd be the only team on
  a bespoke setup.

### C2. The same frodo pipeline, as a workflow

Same make targets, different shell:

```yaml
# .github/workflows/deploy.yml (in frodo itself)
on:
  push:
    branches: [main, "release/sprint-*"]
jobs:
  ci:
    runs-on: codebuild-frodo-${{ github.run_id }}-${{ github.run_attempt }}
    steps: [checkout, run: make ci]
  deploy:
    needs: ci
    environment: ${{ env_from_branch }}   # prod environment = required reviewers
    runs-on: codebuild-frodo-${{ github.run_id }}-${{ github.run_attempt }}
    steps: [checkout, run: make publish bundle-deploy smoke ENV=…]
```

Versus the house pattern, where this same sequence is Terraform in the infra
repo and the buildspecs call the same targets.

### C3. The trade-offs

| Axis | House pattern (CodePipeline) | Actions on CodeBuild runners |
|---|---|---|
| **Step capabilities** | equal — same shell, same make targets | equal |
| **Pipeline shape lives in** | infra repo (Terraform) — changing one repo's CI = infra PR, shared-module blast radius | each repo's `.github/workflows/` — changed in the same PR as the code |
| **Template sharing** | shared Terraform module (rigid, one place) | reusable workflows (shared *and* per-repo overridable) |
| **PR dev experience** | CodeBuild status check; logs in AWS console; test/coverage dashboards in CodeBuild Reports | checks, logs, annotations inline in the PR |
| **Places to touch for a change** | two (infra repo + app repo make target) | one (the repo) |
| **Post-handover operability** | the client's muscle memory — every team there runs this | bespoke to our lane unless their org already uses Actions |
| **Preconditions** | connection (being provisioned) — none left | connection **+ Actions enabled on their GitHub** (unconfirmed) |
| **Who debugs it in a year** | their platform team, instantly familiar | whoever inherits it, from our docs |

### C4. What the alternative buys vs what it costs

| Buys | Costs |
|---|---|
| better PR feedback loop (inline, parallel) | a setup no other client team operates |
| pipeline changes reviewed with the code | depends on an unconfirmed GHES capability |
| one place instead of two | diverges from the stated client preference |
| reusable workflows > rigid shared module | handover burden shifts to documentation |

> **Recommendation (C).** Default to the **house pattern**. The capability
> gap is zero, the DX gap is real but bounded (and partly recovered by
> CodeBuild Reports + everything running locally via make), and the decisive
> criterion is handover: the client's team will support this for years after
> we leave. Revisit only if the GHES answer shows Actions is an established,
> supported path in their org.

---

## Part D — GitFlow: branches, tags, or hybrid

### D1. The three options

**1 · Release branches (their way).** Promotion = push a branch; stabilize by
cherry-picking onto it; merge back after.

```mermaid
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
  merge "release/sprint-12"
```

**2 · Release tags (our earlier lean).** Promotion = tag a commit on `main`;
one linear history; version is the tag.

```mermaid
gitGraph
  commit
  commit tag: "v1.4.0 → stg+prod"
  commit
  commit tag: "v1.5.0"
```

**3 · Hybrid: branches trigger, tags record.** Their branches drive the
pipelines untouched; the stg pipeline's publish step **tags the commit** with
the version it published.

```mermaid
gitGraph
  commit
  branch "release/sprint-12"
  checkout "release/sprint-12"
  commit id: "cut" tag: "frodo-v1.4.0"
  checkout main
  commit
  checkout "release/sprint-12"
  commit id: "fix" tag: "frodo-v1.4.1"
  checkout main
  merge "release/sprint-12"
```

### D2. Trade-offs

| Axis | Branches only | Tags only | Hybrid |
|---|---|---|---|
| Stabilization / hotfix story | ✅ branch is a place for fixes | ❌ no place — you'd improvise a branch under pressure | ✅ same as branches |
| "What exactly is in prod?" | a moving branch — needs a commit lookup | ✅ one immutable tag | ✅ one immutable tag |
| Version derivation (wheels) | separate bump mechanism needed | ✅ from the tag | ✅ from the tag (stamped at publish) |
| Merge-back debt | ❌ exists, must be policed | none | ❌ same as branches — needs a guard |
| House alignment | ✅ exactly their pattern | ❌ diverges | ✅ their pattern + an addition |
| ml_serving (Go) | tags needed anyway — inconsistent | ✅ consistent | ✅ consistent |

### D3. Recommendation

> **Recommendation (D).** The **hybrid**: adopt `release/sprint-*` branches
> as the promotion trigger (house pattern, real stabilization story) and have
> the stg publish step tag the released commit (immutable audit trail +
> version derivation; ml_serving tags natively anyway). Cost: one discipline
> — a merge-back guard (a PR check asserting the previous release branch is
> merged back before a new one is cut). To the client this is framed as an
> addition to their pattern, not a change.

### D4. What we need to settle in this meeting

1. **CI/CD system**: house pattern (CodePipeline) as default — any objection strong enough
   to wait for / argue the Actions route?
2. **GitFlow**: hybrid as proposed?

Already in motion: the client has been asked whether Actions is enabled (and
used) on their GitHub instance — answer pending; it closes Part C either way.
