# Primer — the AWS CI/CD stack behind the client's house pattern

> Background reading for `scratch/cicd_codepipeline_plan.md` and the
> batch-04 Terraform example. Covers what each service is, how they
> compose, and where the official docs are. 2026-12-09.

## 0. The cast

| Service | Role in the pattern | One-liner |
|---|---|---|
| **CodeConnections** | GitHub ↔ AWS bridge | an installed GitHub App that lets AWS services clone repos and receive push events — no PATs, no deploy keys |
| **CodePipeline** | orchestrator | sequences stages, moves artifacts between them via S3, holds approvals; does no work itself |
| **CodeBuild** | the worker | runs a container that executes shell commands from a `buildspec.yml`; every real step (test, build, publish, deploy-CLI) happens here |
| **CodeDeploy** | ECS/Lambda/EC2 deployer | blue/green traffic shifting with health-check rollback — **agent-lane relevant only**, and not for EKS |
| **ECR** | docker registry | image store with immutable tags + content digests |
| **CodeArtifact** | package registry | pip/npm/maven-style index — where frodo wheels go |
| **S3** | artifact bus + state | pipeline artifacts travel as zips in a bucket; Terraform state lives in another |
| **Secrets Manager / IAM** | auth | CodeBuild runs under an IAM service role; non-AWS creds (Databricks SP) come from Secrets Manager |

Docs root: <https://docs.aws.amazon.com/codepipeline/latest/userguide/welcome.html>

## 1. How they compose (one push, end to end)

```mermaid
flowchart LR
  GH["GitHub repo"] -->|"push event<br/>(via GitHub App)"| CC["CodeConnections"]
  CC -->|trigger + clone| CP["CodePipeline"]
  subgraph CP_STAGES["pipeline stages"]
    SRC["Source<br/>(clone → S3 zip)"] --> BLD["Build<br/>(CodeBuild)"]
    BLD --> APR["Approve<br/>(human, prod)"]
    APR --> DEP["Deploy<br/>(CodeBuild CLI steps,<br/>or CodeDeploy for ECS)"]
  end
  CP --- CP_STAGES
  BLD <-->|pull/push images,<br/>wheels| REG["ECR / CodeArtifact"]
  SRC -.->|artifact zips| S3[("S3 artifact bucket")]
  BLD -.-> S3
  DEP -.-> S3
  BLD -->|AssumeRole| IAM["IAM service roles"]
  BLD -->|GetSecretValue| SM["Secrets Manager"]
```

Key mental model: **CodePipeline is a state machine, CodeBuild is the only
thing that computes.** Artifacts between stages are just zips in S3 that the
next stage's container downloads.

## 2. CodeConnections

- A **connection** = an installation of the AWS "Connector for GitHub" App on
  the GitHub org, plus an AWS-side ARN you reference in pipelines. Someone
  with GitHub org rights completes a one-time OAuth handshake ("pending" →
  "available"). **This is what the client is provisioning on our accounts.**
- Works with GitHub.com and **GitHub Enterprise Server** (via a "host"
  resource pointing at the GHES URL).
- Grants two things: clone access (Source action) and push/PR **webhook
  events** (pipeline triggers, CodeBuild PR builds).
- Source action output modes: default zip snapshot vs
  `CODEBUILD_CLONE_REF` = **full git clone** (real `.git`, needed for
  commit-sha env vars, tags, setuptools-scm). The example uses full clone.

Docs: <https://docs.aws.amazon.com/dtconsole/latest/userguide/welcome-connections.html>

## 3. CodePipeline

### Concepts

| Concept | Meaning |
|---|---|
| **Pipeline** | ordered list of **stages**; each stage has 1+ **actions** |
| **Action** | one unit: Source / Build / Approval / Deploy / Invoke — each backed by a **provider** (CodeStarSourceConnection, CodeBuild, Manual, CodeDeployToECS, Lambda, …) |
| **Artifact** | named zip in the pipeline's S3 bucket; actions declare input/output artifacts — that's how data flows |
| **Execution** | one run of the whole pipeline, pinned to one source revision |
| **`pipeline_type = "V2"`** | the current pipeline generation — the field only exists because old pipelines predate it; always V2 |
| **Execution mode** | `SUPERSEDED` (newer run overtakes), **`QUEUED`** (runs line up, each completes — the client's choice), `PARALLEL` |
| **Trigger filters** | git push filters on **branches, tags, or file paths** — this is where `release/sprint-*` lives (and where a tag filter would live instead) |
| **Manual approval** | a native action; execution parks (up to 7 days) until an IAM-permitted human approves/rejects in the console (optionally SNS-notified) |

### One execution

```mermaid
sequenceDiagram
  participant GH as GitHub
  participant CP as CodePipeline (V2, QUEUED)
  participant S3 as S3 artifacts
  participant CB as CodeBuild
  participant REG as CodeArtifact / ECR
  participant H as Approver
  participant TGT as Databricks / MWAA

  GH->>CP: push matches trigger filter
  CP->>S3: Source action: clone → SourceArtifact.zip
  CP->>CB: Test action (input: SourceArtifact)
  CB->>CB: make ci — lint, unit tests, coverage gate
  CB->>S3: output: TestReports.zip (junit.xml, coverage.xml)
  Note over CB: same files also feed CodeBuild Reports →<br/>test + coverage dashboards per run
  CP->>CB: Build action (input: SourceArtifact)
  CB->>REG: publish wheel / push image (immutable version)
  CB->>S3: output: BuildArtifact.zip (exact version/digest + deploy templates)
  CP->>H: Approve action (prod) — execution parks
  H-->>CP: approve
  CP->>CB: Deploy action (input: BuildArtifact)
  CB->>REG: resolve the pinned version/digest
  CB->>TGT: bundle deploy / DAG sync
  Note over CP: fail anywhere → execution Failed,<br/>nothing downstream runs
```

- Retry: a failed stage can be retried from the console without re-running
  earlier stages.
- There is **no native Databricks / CodeArtifact-publish / MWAA action** —
  all of those are CodeBuild actions running CLIs (the center of gravity of
  our plan).

Docs: <https://docs.aws.amazon.com/codepipeline/latest/userguide/concepts.html> ·
triggers/filters: <https://docs.aws.amazon.com/codepipeline/latest/userguide/pipelines-triggers.html> ·
action reference: <https://docs.aws.amazon.com/codepipeline/latest/userguide/action-reference.html>

## 4. CodeBuild

### The unit: a **project**

| Piece | What it is |
|---|---|
| **environment** | container image (`aws/codebuild/standard:7.0` = Ubuntu + common toolchains) + compute size + env vars; `privileged_mode: true` enables docker-in-docker |
| **source** | `CODEPIPELINE` (fed by the pipeline) or GitHub-direct (for standalone PR checks) |
| **service role** | the IAM role the build runs as — this is *all* the auth the build has toward AWS |
| **buildspec** | the script; either a file in the repo or **baked into the project** (the client bakes it into Terraform — repo can't change its own build) |

### buildspec.yml anatomy

```yaml
version: 0.2
env:
  secrets-manager:                  # secret → env var, no plaintext
    DATABRICKS_CLIENT_SECRET: "my-secret-id:client_secret"
phases:
  install:    {commands: [...]}     # toolchain setup
  pre_build:  {commands: [...]}     # validation, logins (fail fast here)
  build:      {commands: [...]}     # the work — exit code 0 or the phase fails
  post_build: {commands: [...]}     # artifact assembly
artifacts:
  base-directory: .pipeline-output
  files: ["**/*"]                   # what gets zipped back to S3
reports:                            # native test/coverage dashboards per run
  unit-tests:
    files: [reports/junit.xml]
    file-format: JUNITXML
  coverage:
    files: [reports/coverage.xml]
    file-format: COBERTURAXML       # pass/fail trends + line-coverage % in console
```

- Useful built-in env vars: `CODEBUILD_RESOLVED_SOURCE_VERSION` (commit sha),
  `CODEBUILD_BUILD_ID` — the example's image tag is built from these.
- **PR checks**: a standalone project with a GitHub **webhook**
  (`PULL_REQUEST_CREATED/UPDATED` filters) builds every PR and reports a
  commit **status check** back to GitHub (logs link to the AWS console).
  This is the pure-AWS answer to Actions' PR CI.
- Same service also offers **CodeBuild-hosted GitHub Actions runners** — the
  hybrid option we benched; one service, two usage modes.

Docs: <https://docs.aws.amazon.com/codebuild/latest/userguide/welcome.html> ·
buildspec reference: <https://docs.aws.amazon.com/codebuild/latest/userguide/build-spec-ref.html> ·
webhooks: <https://docs.aws.amazon.com/codebuild/latest/userguide/github-webhook.html>

## 5. CodeDeploy — ECS blue/green (agent-lane reference)

Only relevant as the example's Deploy stage; supports ECS/Lambda/EC2 — **not
EKS** (the agent lane would use helm/Argo from a CodeBuild step instead).

```mermaid
flowchart LR
  LB["Load Balancer"]
  subgraph ECS["ECS service"]
    B["blue tasks<br/>(current version)"] ; G["green tasks<br/>(new version)"]
  end
  LB ==>|before| B
  LB -.->|after| G
  CD["CodeDeploy"] -->|1: start new tasks| G
  CD -->|2: health-check them| G
  CD -->|3: switch traffic to new| LB
  CD -->|"4: terminate old tasks (after wait)"| B
  CD -->|on failure: route back| B
```

Inputs per deployment (the artifact contract): `taskdef.json` (with an
`<IMAGE1_NAME>` placeholder), `appspec.yaml`, `imageDetail.json` (the digest).
Rollback = automatic re-route to blue on failed health checks.

Docs: <https://docs.aws.amazon.com/codedeploy/latest/userguide/deployment-type-bluegreen.html> ·
tutorial (the example's exact shape): <https://docs.aws.amazon.com/codepipeline/latest/userguide/tutorials-ecs-ecr-codedeploy.html>

## 6. ECR & CodeArtifact (the two artifact stores)

| | ECR | CodeArtifact |
|---|---|---|
| Holds | docker images (agent) | wheels (frodo); could proxy PyPI |
| Addressing | tag (mutable by default) or **digest** `repo@sha256:...` | package + PEP 440 version |
| Immutability | `image_tag_mutability = IMMUTABLE` per repo (the example sets it) | a published version can **never be overwritten** (native) |
| Auth | `aws ecr get-login-password` → docker login | `aws codeartifact get-authorization-token` → 12 h token for pip/twine/uv |
| Structure | repository per app (per env, in their pattern) | **domain** → repositories (e.g. `dev`, `release`), with optional upstream chaining |

The shared discipline: deploy **by digest / exact version**, never by a
mutable name — the example does it for images; our plan mirrors it for wheels.

Docs: <https://docs.aws.amazon.com/AmazonECR/latest/userguide/what-is-ecr.html> ·
<https://docs.aws.amazon.com/codeartifact/latest/ug/welcome.html>

## 7. Auth model (who may do what)

```mermaid
flowchart TD
  CP["CodePipeline<br/>(pipeline role)"] -->|StartBuild| CB["CodeBuild<br/>(build role)"]
  CP -->|UseConnection| CC["CodeConnections"]
  CP -->|r/w| S3[("artifact bucket")]
  CB -->|push/pull| ECR
  CB -->|publish| CA["CodeArtifact"]
  CB -->|GetSecretValue| SM["Secrets Manager"] --> DBX["Databricks SP creds"]
  CB -->|s3 sync| MWAA[("MWAA DAG bucket")]
```

- Three service roles per env (pipeline / build / deploy) — in the client's
  pattern they are **inputs** to the Terraform, owned elsewhere.
- Databricks is outside IAM: a per-env **service principal** whose
  client-id/secret sit in Secrets Manager and are injected via the
  buildspec's `secrets-manager` block.

## 8. Billing, in one breath

CodePipeline V2 bills per **action-minute**; CodeBuild per build-minute by
compute size (SMALL ≈ the default); CodeConnections free; ECR/CodeArtifact/S3
= storage + requests. Cost profile is negligible at our scale — not a
decision factor.

## 9. Visual references

- CodePipeline concepts diagram (stages/actions/artifacts):
  <https://docs.aws.amazon.com/codepipeline/latest/userguide/concepts.html>
- ECS blue/green with CodePipeline — architecture picture in the AWS blog:
  <https://aws.amazon.com/blogs/devops/blue-green-deployments-with-aws-codedeploy-on-amazon-ecs/>
- CodeBuild-hosted GitHub Actions runners (the hybrid option, for contrast):
  <https://docs.aws.amazon.com/codebuild/latest/userguide/action-runner.html>
- Terraform AWS provider resources used by the example:
  [`aws_codepipeline`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/codepipeline) ·
  [`aws_codebuild_project`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/codebuild_project) ·
  [`aws_codedeploy_deployment_group`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/codedeploy_deployment_group) ·
  [`aws_ecr_repository`](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecr_repository)
