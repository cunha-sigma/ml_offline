# Project-wide CI/CD and environments

> **Status:** research note, 2026-11-26; updated 2026-12-01 with the
client's answers (`docs/batch_04/md/`). The first-round questions are
**answered**: CI/CD is not mandated but the client prefers alignment
with their **AWS CodePipeline** practice; environment structure is
ours to propose (their norm: dev + stg in one account, prod separate);
**no data constraints per environment** — prod data sharable to
dev/stg for model lab work. Follow-up received 2026-12-07: a
Terraform example of their CodePipeline pattern, the **GitHub
connection being provisioned on our AWS accounts**, and the canary
answer (no usable ad-server sandbox; scoped line routing is the
direction). Still open: executor capacity, Databricks reachability
from CodeBuild, ops ownership, whether Actions is enabled on their
GitHub instance, and the CI-executor decision itself (a team call —
`design_docs/OPEN_QUESTIONS.md`).

Two platform facts frame the options: the client's GitHub is
**Enterprise Server** (self-hosted — no GitHub-hosted runners), and
their CI runs **inside AWS** (GitHub-backed CodePipeline for both
infra and application code).

## Environments

Topology is settled in the ML design: **dev + prod, no staging** — and
that is not a gap:

- For the **model**, the rollout process is the staging environment:
  fleet load at 0% traffic, shadow on real traffic, guarded canary —
  stronger evidence than any synthetic stage.
- For the **pipelines**, dev plus the release-tag promotion gate plays
  the same role: merge deploys to dev, DAGs prove themselves there, a
  tag promotes to prod.
- For the **agent**, the same two environments apply, with one special
  need: dev has no real ad server, so the agent needs a
  replay/fixture harness to bid against (see the agent section).

The client's answers (batch-04) settled the open half:

| Point | Answer |
|---|---|
| Structure | ours to propose — our dev + prod design stands; the client's own norm is dev + stg in one account, **prod in a separate account**, which informs the topology proposal |
| Data per environment | **"no constraints"** — data sharing can give dev (and stg, if we had one) access to production data for model exploration and lab work; dev-as-lab is unblocked |
| Still open | the sharing *mechanism* (the DE-lane cross-account question) and the field-level privacy review (drop/hash/retain) — policy is cleared, mechanics and PII rules are not |

A third environment only earns its place if something forces it;
nothing in the design needs one, and the client mandates nothing.

## CI platform, after the client's answer

The ML repos' design insulates the choice: workflow files only call
make targets, so switching CI tools rewrites thin workflow files and
nothing else. The client answered: **not a hard requirement, but the
preference is their practice — AWS CodePipeline** ("limited on the
tooling we can use"); their approach docs are promised. The re-ranked
options:

| Option | What we build | Standing |
|---|---|---|
| **Hybrid: GitHub Actions workflows on CodeBuild-hosted runners** | our Actions YAML as designed, `runs-on` pointing at CodeBuild; IAM roles per environment | the lead candidate: CodeBuild registers an **ephemeral runner per job** (no fleet to operate), credentials are native IAM, the compute is the client's own tooling — and the workflow layer both ML repos already designed survives unchanged. Preconditions to confirm: Actions enabled on their GitHub instance; the CodeBuild-runner feature + the GitHub connection allowed |
| Pure CodePipeline/CodeBuild, the client's practice | buildspecs calling our make targets + per-environment IAM roles | maximal alignment; same managed-executor and IAM benefits; costs the Actions workflow layer (buildspecs instead) and a clunkier PR-check experience |
| Actions on a client-shared runner pool | workflow files + credential wiring | only if their GHES has a pool and the CodeBuild-runner path is refused |
| Our own ephemeral runners (EC2/Fargate) | runner infra, toolchain image, IAM, ops | last resort; the permanent ops tax for a thing that is not the product |

What made the CodePipeline path win on paper: our old hard problems —
GHES has no hosted runners, GitHub→AWS keyless auth needs the instance
reachable by AWS, someone must own runner machines — **exist only in
the Actions branch**. CI running inside AWS dissolves all three:
executors are managed, credentials are IAM roles, and in-network
placement (which the agent's cluster deploys need) comes for free.
What CodePipeline still has to prove: capacity
for us, Databricks API reachability from CodeBuild (Secrets Manager
for the token, their pattern), and operations ownership.

The follow-up (2026-12-07, `docs/batch_04/md/ryan_followup.md`) moved
two pieces: the client is **provisioning the GitHub connection
(CodeConnections) on our AWS accounts** — the shared prerequisite of
both leading options, and the hybrid's precondition 2 — and the
Terraform example shows the house pattern concretely: Pipeline V2
with queued execution, full-clone CodeConnections source, CodeBuild
shell buildspecs (our make targets drop straight in), native
manual-approval actions, digest-pinned images. One conscious
divergence for the decision: their promotion runs on
**release branches** (`release/sprint-*` push filters); our repos
decided **release tags** — their tooling supports both, so this is a
choice to state, not a conflict. The hybrid's remaining unknown is a
single question: **is Actions enabled on their GitHub instance.**

The decision itself is reopened, not taken: "GitHub Actions from the
start" was decided before this answer and the switch is a team call
(`design_docs/OPEN_QUESTIONS.md`, team table) — affecting both code
repos' CI designs.

## Two canaries, orthogonal by design

Both lanes run progressive delivery, at different layers:

```mermaid
flowchart TB
  subgraph AGENT["Agent canary — infrastructure layer"]
    direction LR
    OLD["pods on image vN"] ~~~ NEW["pods on image vN+1"]
  end
  subgraph ML["ML canary — in-process, config-driven"]
    direction LR
    CH["champion model"] ~~~ CL["challenger model"]
  end
  REQ["request"] --> AGENT
  AGENT -->|"any pod"| ML
  CFG[("rollout config<br/>same on every pod")] --> ML
```

They compose cleanly because the ML assignment is **per-request and
deterministic** — the same request gets the same model on every pod,
whatever image the pod runs:

```mermaid
flowchart LR
  R["request<br/>unit = X"] --> P1["pod on image vN"]
  R --> P2["pod on image vN+1"]
  P1 --> H1["hash(salt + X)"]
  P2 --> H2["hash(salt + X)"]
  H1 --> ARM["same arm,<br/>same model"]
  H2 --> ARM
```

Consequence during an agent image canary: both model arms receive the
same old/new-image traffic mix, so whatever the new image changes hits
both arms equally — it can never tilt the champion-vs-challenger
comparison, only add noise (at worst, a longer bake for the same
confidence).

**The assignment function.** No state, no coin flip, no lookup —
arithmetic on the request itself:

```mermaid
flowchart LR
  REQ2["request"] --> U["routing unit:<br/>value of the one request field<br/>the config names<br/>(request id, publisher, household)"]
  SALT["salt<br/>(random string, fixed for<br/>the experiment's lifetime)"] --> H["hash(salt + unit)"]
  U --> H
  H -->|"bottom 10% of<br/>hash space"| CHL["challenger"]
  H -->|"rest"| CHA["champion"]
```

| Property | Meaning | Why it matters |
|---|---|---|
| Deterministic everywhere | assignment depends only on salt + unit + config revision — never on pod identity | the ML canary is independent of whatever happens at the infrastructure layer |
| Unit-sticky | while the salt is fixed, every request whose unit field holds value X lands in the same arm | a household seen a thousand times stays in one arm; its outcomes stay attributable to one model |
| Fresh per experiment | rotating the salt reshuffles every unit | no fixed population is "the challenger population" forever |

In one line: *the load balancer picks the pod; the hash picks the
model — any pod, same request, same model, which is why the two
canaries never fight.*

**A third layer sits above both, and it is not ours:** the ad server
decides which **line items** are routed to the custom bidder at all
(batch-04 follow-up: no usable sandbox exists, so the initial ramp
will be real traffic scoped to specific lines). Mechanically it is
orthogonal too — the lib hashes whatever requests arrive. The one
coupling is the **evidence budget**: routed volume sets how fast the
model canary's readouts accumulate, so the first models' bake times
and arm sizes are chosen against that volume — an input we read, not
a knob we own.

Why not one shared canary mechanism:

| Dimension | In-lib, per-request (ours) | One infrastructure split |
|---|---|---|
| Granularity | unit-sticky assignment in-process, after the request arrived; shadow scores **both** models on the same request in the same process | no pod- or mesh-level split can do either |
| Cadence | model rollouts happen every retrain | image rollouts are rare; coupling them makes every model refresh a fleet deploy |
| Rollback | a config flip, picked up on the next poll | a redeploy — the cheap path gets coupled to the expensive one |
| Evidence | arm/version/revision stamped into every decision row; feeds the per-arm readouts and the split check | nothing recorded about model assignment |

The two real coupling points, and their guards:

| Coupling point | Failure mode | Guard |
|---|---|---|
| Payload-field compatibility | a model consuming a request field only the newer agent image sends defaults on old pods and scores fully on new ones — model performance varies by pod, polluting the readout | such a model ships only after the **whole fleet** sends the field, not just the canary pods; the per-row defaulted-fields list makes violations visible |
| Lib-version skew mid-rollout | a rollout-config shape only the newer lib accepts advances part of the fleet while older pods reject it — the real traffic split drifts from the configured one | two guards: (1) the ML lib **fails static** — a pod that cannot read the new config or load the new model just keeps serving the last working version, no issue; (2) the config says what the split *should* be (e.g. 10% challenger) and the decision rows show what it *actually* was — if part of the fleet never advanced, the numbers will not match, and evidence from mismatched periods is thrown away, never judged |

Operational rule: **coordinate calendars, not mechanisms.** No ML A/B
while the agent fleet is mid-image-canary, and vice versa for risky
agent changes — not because the split biases, but because a guardrail
breach during overlap is ambiguous about its cause. One shared
"who is rolling out this week" view is all it takes.

Parked candidate ask (not sent): an agent build identifier on decision
rows, so an image-mix effect can be sliced post hoc. Cheap to add,
not needed until it is.

## What the Bidder Agent side will need

Expected shape, so the whole team plans against one picture:

- **Lib adoption** — the ML serving lib is a pinned Go module
  dependency; a lib release changes nothing until the agent bumps the
  pin in a reviewed PR. Same two-step adoption pattern the DAG repo
  uses for wheels.
- **Agent CI** — Go build + unit tests; container build that packages
  the lib's native ONNX runtime (right architecture, shared library
  present); an integration test loading the lib's committed fixture
  model inside the built image; image pushed to a container registry
  per environment. No ML infrastructure appears anywhere in it — the
  lib and its fixtures are the contract.
- **Agent CD** — deploy to the bidder's k8s cluster with pod-level
  progressive delivery; rollback = redeploy; per-environment
  clusters or namespaces; the config/secrets path; and the ML lib's
  process settings wired per
  environment.
- **Performance stage, in dev** — dev has no real ad server, so a
  replay/fixture harness plays its role (e.g. k6 firing recorded
  bid-request payloads at the agent); the load/latency tests run
  there, against the latency budget, gating promotion to prod.

## Client questions — status after batch-04

The first round was sent (plus two the team added: IaC tooling,
canary environment) and answered 2026-12-01 — the Q&A is in
`docs/batch_04/md/cicd_questions_and_answers.md`:

| Question | Status |
|---|---|
| CI/CD platform autonomy | answered: not mandated, CodePipeline preferred; **the "what does it come with" half is open** (capacity, AWS/Databricks reach, ops ownership — docs promised) |
| Environment structure | answered: ours to propose; their norm dev+stg / separate prod |
| Data per environment | answered: no constraints; sharing can be set up |
| IaC tooling (team's addition) | answered: Terraform, S3 state, CodePipeline-driven; no Terraform Cloud |
| Canary environment (team's addition) | answered 2026-12-07, largely: **no usable ad-server sandbox** (exists, unused by the client); direction is mocked traffic or routing specific line items to the custom bidder; final mechanism pending the contact's follow-up (`md/ryan_followup.md`) |

The sandbox answer settles a held question negatively: there is no
pre-production ad-server traffic to test against — the
**replay/fixture harness is the plan**, not a fallback, and the first
contact with real ad-server traffic is the production canary with
scoped line routing.

### Next ping

1. Executor capacity for our workloads, Databricks API reachability
   from CodeBuild, and operations ownership (the example answered the
   pattern; these three remain).
2. Is **GitHub Actions enabled** on their GitHub instance — the
   hybrid's single remaining precondition.
3. The final traffic mechanism from the canary brainstorm, and the
   **expected routed traffic volume per ramp stage** — the evidence
   budget behind the first models' bake times and arm sizes.
4. The data-sharing mechanics for dev/stg access to production data —
   with the DE lane in the loop (cross-account grants, Lake Formation
   sharing, or export buckets).

### Held for later (unchanged)

- Container registry and k8s cluster provisioning/ownership for the
  Bidder Agent, and any preferred progressive-delivery tooling (the
  shared Terraform example is their ECS reference; the EKS adaptation
  is the agent lane's).
