# CI/CD follow-up answers — batch-04 update (2026-12-07)

> Anonymized conversion of the batch-04 follow-up messages (the
> client infrastructure contact, name redacted). Accompanied by
> `../terraform_deployment_example.zip`, extracted to `../terraform/`
> — client-original code, kept verbatim.

## On the canary / traffic-testing question

The ad server does not have a good way to test traffic. A sandbox
environment exists, but due to its limitations the client does not
use it. The contact will brainstorm additional ways to **mock
traffic or route specific line items to the custom bidder**.

## On the CI/CD platform

The contact shared a Terraform example of how the client leverages
CodePipeline with ECS ("it will look different for your team based
on the tooling — I believe you are leveraging EKS; feel free to
suggest a different approach"), and is **setting up a GitHub
connection (CodeConnections) on our AWS accounts in the meantime**.

What the example shows (the client's house pattern):

- CodePipeline **V2**, `QUEUED` execution mode; per-environment
  tfvars with a separate Terraform state per environment.
- Source: `CodeStarSourceConnection` against the GitHub repo, full
  clone; automatic-start push filters per environment — dev from
  `main`, stg/prod filtered to **`release/sprint-*` branches**
  (release-branch promotion, not release tags).
- Build: CodeBuild with a shell `buildspec` (docker build → ECR under
  a commit-and-build tag, image pinned by **digest** in
  `imageDetail.json`).
- Prod only: a native **manual-approval action** before deploy.
- Deploy: `CodeDeployToECS` blue/green (taskdef + appspec artifact
  contract); ECS runtime secret injection via Secrets Manager.
