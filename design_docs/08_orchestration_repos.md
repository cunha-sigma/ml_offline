# 08 — Orchestration and repos

How code becomes running pipelines: the two repos, how pipelines are
defined and submitted, environments, CI/CD, and testing. Mechanics
only — what each pipeline does lives in its own doc.

## The two repos

The split follows one principle: the workload repo is the production
line, the DAG repo holds everything that says what gets built on it.

- Workload repo — pipeline-agnostic machinery: the versioned Python
  package (shared feature layer, cleaned ETL, label build, feature
  materialization, training pipeline stages, evaluation and readout
  logic — plus the config schemas those workloads consume), published
  as a wheel per release. It contains no job definitions and nothing
  model-specific, with one exception: the standing deployment jobs
  (below). Test fixtures are fixtures, not definitions.
- DAG repo — all definitions: a small framework (job-spec builders,
  parameter parsing — it renders Databricks run specs as data and never
  imports the workload package) and one folder per pipeline holding the
  DAG file, the pipeline YAML (parameters used at DAG rendering:
  schedule, compute tier, `package_version`), the model configuration
  the training run consumes, and the rollout policy the run passes
  through to the registry. Everything that defines Model A lives in its
  folder; adding Model B is a new folder, no workload change.

The MWAA parse-time environment decides the split on its own. The
scheduler imports every DAG file continuously, in its own constrained
Python environment: heavy imports slow every parse and every
development loop, a stray workload import can break the scheduler's
view of all DAGs, and changing MWAA's dependencies is a slow, risky
environment update. ML code is dependency-heavy and large — the wrong
tenant for that runtime. The workload package is never imported at
parse time; its only import into the DAG repo is the config-schema
subpackage, in CI (below).

Layouts:

```
dag-repo/                          workload-repo/
  framework/                         src/<package>/
    job_specs.py                       features/     (shared layer)
    params.py                          etl/          (cleaned)
    env.py                             labels/
  pipelines/                           training/     (pipeline stages)
    training_pixel_purchase/           evaluation/   (gate + readout logic)
      dag.py                           ingestion/    (decision-log ingest
      pipeline.yaml                      + readout-table build)
      training.yaml  (model            monitoring/   (metrics + trigger
        configuration)                   evaluation)
      rollout.yaml   (policy)          schemas/      (config schemas, light
    training_pixel_page_view/            import path: no ML deps)
    cleaned_etl/                     resources/
    labels/
    feature_materialization/           deployment_job.yml
    hot_features/                    databricks.yml  (bundle targets)
    decision_ingest/                 tests/  (incl. fixture configs)
    monitoring/     (per-model thresholds
      in its YAML)
    backfill/
  tests/
  requirements.txt  (minimal, pinned, rarely changes)
```

## Pipelines are submitted, not pre-created

Airflow chains the stages: each pipeline stage is submitted as its own
single-task Databricks run — compute from the pipeline YAML's tier, the
wheel pinned to the YAML's `package_version` — through the Airflow
Databricks provider (submit and wait for terminal state), and the DAG
sequences them. Databricks never orchestrates; it only runs what it
receives. No standing job objects exist for the pipelines; a pipeline
is its folder. Run modes are Airflow logic too: the mode arrives as a
trigger parameter and the DAG skips the stages the mode leaves out
(`05_training.md`, Run modes); how exactly is the DAG repo's choice.

Version coupling is explicit: a run executes exactly the package
version its pipeline pins, so deploying a new workload release changes
nothing until a pipeline opts in. One model can adopt a new version
while another stays. The inter-repo contract is therefore the workload
entry-point signatures and config schemas, versioned with the package
itself; changing them is a release plus a per-pipeline YAML bump — two
reviews by design, no deploy-ordering window.

| DAG | Trigger / cadence | Workload entry points | Depends on |
|---|---|---|---|
| cleaned ETL | inbound cadence per dataset (hourly/daily tiers) | etl | curated data arrival (sensor) |
| labels | daily, after attribution lands | label build | cleaned attribution + impressions |
| feature materialization | per bucket cadence | materialization | cleaned partitions |
| hot features | ~10 min | hot-feature compute | cleaned (freshness floor) |
| training (one per model) | `09_monitoring.md`'s triggers + manual | training pipeline stages | matured labels + feature tables |
| decision-log ingest + readout tables | ~30 min (proposal, `09_monitoring.md`) | ingestion and readout workloads | decision-log landing zone |
| monitoring | daily, after ingest and label maturation (`09_monitoring.md`) | monitoring workloads (metrics + trigger evaluation) | decisions, readout tables, matured labels |
| backfill | manual, parametrized (workloads, range) | the affected workloads, in dependency order | — |

The backfill DAG exists for the events that rewrite history: the client's
attribution reprocessing (rebuild cleaned attribution → labels →
downstream for the affected range, `02_datasets.md`), a new feature
definition version needing its history materialized
(`04_features.md`), or a fix in our own logic. It runs the same
workloads as the scheduled DAGs — reruns and backfills are the same
idempotent partition overwrite, only the range differs — but chains
them across pipelines for one range as a single operation.

Pipeline contents per doc: cleaned layer `02_datasets.md`, labels
`03_labels.md`, materialization and hot features `04_features.md`,
training `05_training.md`, decision ingest with the readout-table
build, and monitoring `09_monitoring.md`. The materialization,
hot-feature, decision-ingest, and monitoring pipelines are single DAGs
parametrized over the models: per-model ownership lives in the data
(each model's key prefixes, `derived.feature_<model>_*`, and
`derived.readout_<model>` tables), not in DAG multiplicity.

## Configs and how they reach their consumers

- Definitions live in the DAG repo (per-pipeline YAMLs); their schemas
  live in the workload package, because the code that consumes a config
  owns its shape. The model configuration's contents are
  `05_training.md`'s; the rollout policy's (evidence mode, gate
  thresholds, bake times, traffic percentages, guardrail bounds) are
  `06_validation_promotion.md`'s. The rollout policy defines how
  the rollout works (the deployment jobs' input, read from the
  registry); the rollout config is the rollout's current state (the
  serving touchpoint the jobs write to S3).
- The DAG passes the workload YAMLs to the run; the run validates them
  against its own schemas at start.
- The training run registers the resolved model configuration and
  rollout policy with the model version (`05_training.md`). Runtime
  consumers that are not DAG-triggered — the deployment jobs — read
  them from the registry, never from the DAG repo.

## The deployment jobs

The two standing Databricks jobs, created from the one bundle in this
repo (the bundle is the jobs' definition files, not the jobs
themselves). They are factory machinery: generic, model-agnostic, their
per-model inputs arriving from the registry — so they belong to the
workload repo. `resources/deployment_job.yml` defines both:
`deploy-register`, triggered by a version registering (export, then
claim and entry write, or the queue), and `deploy-readout`, scheduled —
one pass that advances, holds, promotes, rolls back, or consumes the
queue (`07_deployment_job.md`, Execution model). A third trigger
exists at runtime: a monitoring alert (`09_monitoring.md`) starts a
`deploy-readout` run through the jobs API, with optional model and
version parameters, executing the abort path immediately instead of
waiting for the next scheduled pass. Every run in either job is
light — none performs inference at the model's own scale, that happens
in training. `databricks.yml` declares the dev and prod targets. The
workload repo's CI deploys them with the bundle per target; they run
the wheel their release shipped, which is correct for machinery. One
definition per job, instantiated per environment by the bundle
targets, settles `07_deployment_job.md`'s environment question.
Attaching `deploy-register` to a newly created model slot happens
once, at the slot's first registration, from the training pipeline.

```mermaid
flowchart LR
  WR["workload repo"] --> CI2["CI: tests, wheel vX published,<br/>bundle deploy (deployment jobs)"]
  CI2 --> WHL[/"versioned wheels"/]
  CI2 --> DJ["deployment jobs ×2<br/>(standing, per target)"]
  DR["DAG repo"] --> CI1["CI: import tests +<br/>config validation vs schemas"]
  WR -. "schemas subpackage<br/>(CI-only import)" .-> CI1
  CI1 --> S3B[/"MWAA DAG bucket"/]
  S3B --> MWAA["MWAA DAGs"]
  MWAA -- "submit run spec<br/>(wheel pinned to vX)" --> RUN["Databricks run"]
  WHL --> RUN
```

## Environments

dev and prod. Working assumption: both live in the same AWS account —
separate S3 prefixes, possibly one MWAA instance per environment, and
separate Databricks environments. The topology is ours to propose; the
client's own practice (batch-04) is dev + stg sharing one account with
prod in a separate one, so a prod account split is the likely
proposal (open question 4). The design does not hinge on it: every environment
parameter (catalog `ml_dev`/`ml_prod`, S3 prefixes, config paths,
workspace) comes from the framework's environment config and the bundle
targets, so an account split later changes deployment targets and the
read grants the client extends, not the design. Pipeline YAMLs may pin different `package_version` per
environment, so prod stays on a known release while dev tracks the
latest. The deployment jobs are instantiated per environment by their
bundle targets. Whether dev gets its own MWAA instance folds into the
standing client question of reusing the client's MWAA versus running our own.

## CI/CD

CI/CD runs on the client's **CodePipeline + CodeBuild** pattern
(decided 2026-12-10, team; GitHub Actions evaluated and rejected on
the handover criterion). PR validation is standalone CodeBuild webhook
projects reporting GitHub status checks; pipelines run on pushes only.
Buildspecs and pipeline shape live in the CI/CD infra repo as
Terraform; they only call make targets owned by each repo, so step
logic stays in-repo and a later system switch rewrites thin shells and
nothing else. The release flow (branch- vs tag-triggered promotion)
and the trigger design are open — open question 5.

- Workload repo: lint + unit tests (including the light-import check:
  importing `schemas` must pull no ML dependencies) → build the wheel →
  publish it versioned to the package index — CodeArtifact as the
  working assumption, origin controls marking the package
  internal-only, so it installs from CI, laptops, notebooks, and
  Databricks runs alike → bundle deploy of the deployment jobs to dev →
  smoke run on fixtures → prod on the release trigger (branch vs tag —
  open question 5).
- DAG repo: DAG import tests (parse must succeed without the workload
  package installed), config validation of every pipeline's YAMLs
  against the workload package's schemas (a CI-only import of the
  schema subpackage — never at DAG parse time), dependency assertions →
  sync to the environment's MWAA bucket. The bucket and requirements
  mechanics assume our own MWAA instance (the directed working
  assumption); under reuse of the client's instance those objects belong to
  their Terraform and our CI targets change accordingly.
- Secrets: one service principal per environment for Databricks and
  Unity Catalog; one MWAA-to-Databricks connection per environment; no
  secrets in either repo.

## Testing

- Workload units: feature definitions against golden vectors (including
  fixed-point key-rendering cases, `04_features.md`); label-build join
  and maturity edges; calibration math (the closed-form base-rate
  correction has an exact expected output); config schema validation
  against fixtures.
- Integration, in dev: each workload submitted against `ml_dev`
  fixtures; the training pipeline end to end on a small snapshot — the
  export parity gate executes inside it by construction.
- DAG repo: parse tests, config-vs-schema validation, dependency
  assertions. No business logic lives there to test.

## Open questions

1. MWAA: reuse the client's instance or run our own — the standing client
   question; decides where DAG code deploys and whether dev gets its
   own instance.
2. Dev data: fixtures only, or a slice of the curated datasets. The
   client cleared the environment policy (batch-04: data sharing can
   give dev access to production data); what remains is the privacy
   compliance review's field-level rules (`PLAN.md` open question 4)
   and the DE lane's access mechanics.
3. Repo hosting: the client's organization or ours.
4. Account topology for dev versus prod: ours to propose. The client's
   own practice (batch-04) is dev + stg in one account and prod in a
   separate one. Low design impact — it moves
   deployment targets, plus the cross-account read grants the client would need
   to extend to the new account — but tracked until settled.
5. Release flow and trigger design — the CI/CD system is decided
   (CodePipeline + CodeBuild, 2026-12-10); still open: the client's
   release-branch promotion (`release/sprint-*`) versus release tags
   versus a hybrid (branches trigger, tags record — the recommendation
   under team discussion), and what triggers what per repo and
   environment. Both repos' pipeline definitions are downstream of it.