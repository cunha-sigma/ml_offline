# ADR-0007: CI/CD runs on the client's CodePipeline + CodeBuild pattern

**Status:** Accepted · **Date:** 2026-12-10 · **Deciders:** project team (2026-12-10 briefing meeting)

**Context.** The client prefers AWS CodePipeline (batch-04; preference, not mandate), shared a Terraform example of their house pattern, and is provisioning the GitHub (CodeConnections) connection on our AWS accounts. The evaluated alternative was GitHub Actions workflows on CodeBuild-hosted runners. CodePipeline has no native integration for our deploy targets (Databricks, CodeArtifact publishing, MWAA), so under either option every step is a CLI command in a CodeBuild container — capabilities are equal by construction.

**Decision.** All project repos' CI/CD runs on the client's house pattern: **CodePipeline (V2) + CodeBuild**, defined as Terraform in the CI/CD infra repo with per-environment instantiation. GitHub Actions is rejected as the project's CI/CD system.

**Why.**
- Handover dominates: the client's team operates CodePipeline everywhere; an Actions setup would be bespoke to this one project.
- Zero capability gap; the dev-experience gap is bounded (CodeBuild Reports for test/coverage, everything runs locally via make).
- Buildspecs stay thin shells calling repo-owned `make` targets — repos own logic, the infra repo owns stage shape — so a later system switch would rewrite shells, not logic.

**Consequences.**
- PR validation is standalone CodeBuild webhook projects reporting GitHub status checks; pipelines never run on PRs (unreviewed code must not reach deploy-grade credentials).
- Deliberately open: the gitflow (release branches vs tags vs hybrid — under team discussion) and the trigger design (what triggers what).
- The Actions-enabled-on-GHES question to the client becomes informational only, no longer blocking.
