# Discussion points with Olena — batch_05 QA docs (2026-12-02)

The docs are aligned with our design; these are the open edges.

## Wording pins (text only, vision is right)

1. **Test plan §3.3** — "rollout happens after all Development and QA
   quality gates have passed" can be misread as *per model version*.
   Pin: gates qualify the **platform release** (code); a model version
   is an artifact of the qualified platform — no QA pipeline fires on
   a registration; its validation is the training gates + the rollout.
2. **Strategy vs test plan** — strategy lists real-traffic validation
   as "shared between TA, Dev, SRE"; the test plan says "ML
   Development performs, QA runs no tests in canary." Align the
   strategy's wording to the test plan.

## Decisions pending (blocking parts of her plan)

3. **Environment architecture** (her §5 options) — same wall as ours:
   no Databricks env, managed services hard to containerize. Joint
   decision (Dev + DevOps + Architect). Her own sequencing agrees:
   serving-consumer scenarios (10.2) start first.
4. **CI platform** — **decided 2026-12-10: CodePipeline + CodeBuild
   on the client's pattern** (PR checks = CodeBuild webhook projects
   with GitHub status checks). Her Phase 3 (CI pipelines, quality
   gates) is unblocked. Her expectations to fold in: 85–90%
   unit-coverage gate, QA smoke blocking merge, branch protection.

## Things QA needs from our side (we should own/plan)

5. **Per-run QA slot provisioning.** Her first-version scenarios need
   a fresh, never-used slot per test run — but a slot today = a
   pipeline folder in the DAG repo = a PR, which a test can't do.
   Proposal: **one standing QA pipeline, deployed once through normal
   CI/CD, with the slot/model name as a trigger parameter**
   (`qa_<run_id>`). Same stages, same wheel, fixture data; everything
   downstream (registry, config path, Redis prefix) derives from the
   name. Leftovers are data, swept by a retention rule. To align with
   Matheus: the parameter is a declared exception to "run-varying
   values are not config" (QA only, like `--set`).
6. **QA rollout policy.** Rollout states at production bake times take
   days; policies are per-model config, so the QA pipeline ships a
   QA `rollout.yaml`: minute-scale bakes, gate 1 off, proxy evidence,
   backdated fixture labels. **Gate 2 stays**: the test *plays the
   approver* by setting the approval tag — QA identity gets tag
   permission in the test env only; the prod invariant is untouched.
   Check: bake times must accept minutes.
7. **Contract pinning (her T10).** Feasible, incrementally. Pinnable
   now: frodo's `schemas/` package (install with pydantic only),
   ml_serving's manifest/rollout-config/decision-record, the golden
   key-rendering cases. Arrives per stage round: table contracts
   (cleaned, labels, features, decisions) — rule: *a stage ships its
   contract*. Not ours: pricing (Bidder lane), pacing (Pacing lane).
   Change signal: frodo's `contract:` changelog entries. Agree with
   her: approval act + vendored copies vs pinned-version imports.
8. **Decision-log sink — time to decide.** She just needs to know
   where decision rows land; nobody ever decided (agent lane owns the
   wiring, "assume S3" since design). Everything points at **S3
   landing zone**: our ingest assumes it, her stack reads it, MinIO
   covers tests. Action: close it with the agent lane, then pin the
   path/format as a T10 contract.
9. **T11 compatibility trigger.** A PR touching manifest/schemas/
   feature mapping builds a **throwaway artifact with the new code**
   (fixture-scale training, local, seconds) → publishes it to an
   agreed test location → her serving scenarios (10.2) load it and
   verify *compatibility only* (loads, maps, defaults, scores —
   never model quality). Agree now: the handoff convention (location
   + metadata + which scenarios). Wire later: one CI job, after the
   CI-platform decision and her framework.
10. **On-demand triggering.** True by design; two surfaces, not one:
    **MWAA API** (DAGs: backfill, pipelines, training with run mode)
    and **Databricks Jobs API** (the deployment jobs, e.g. the abort
    run). We owe: a trigger-contract page in the DAG repo (each DAG's
    `conf` keys) and QA-identity permissions on both APIs in the test
    env (rides the MWAA one-pager to DevOps).

## Small flags

11. **"Valkey"** — her docs say Valkey where we say Redis. Vocabulary
    or an infra decision we missed?
12. **Oracle tolerance** — her oracle is ONNX Runtime for Node.js;
    pin the tolerance to the same 1e-4 as the export/parity gates.
13. **Her assumptions on the client** — sanitized test data (bid
    requests, pipeline records) and the AI subscription for the AI
    harness: both should ride our existing client-asks channel.
