# CI/CD and environments — our questions, the client's answers

> Anonymized conversion (2026-12-01) of the batch-04 Q&A. The answers
> came from a client infrastructure contact (name redacted). The
> contact also shared the revised infra doc (`Infra + Data Context.md`
> in this folder) and the architecture diagram PDF (original only).

## Questions from the team

1. CI/CD platform — are we required to use an existing CI/CD platform
   of yours, or may we propose the setup we think fits this project
   best? If there is a required or preferred platform, what does it
   come with: machines that run the jobs (and capacity for us), access
   from those machines to our AWS accounts and Databricks, and a team
   that operates the platform?
2. Environment structure — must we follow a mandated environment
   structure (e.g. dev/stg/prd), or can we propose the one that fits
   this project?
3. Data availability per environment — what are the policy constraints
   on data in each environment? In particular: can the dev environment
   access real production data so model exploration and lab work
   happen in dev rather than against prod?
4. For infrastructure, do you currently use a dedicated IaC platform
   (e.g. Terraform Cloud)? If not, would you prefer that we run our
   Terraform/Terragrunt deployments directly through the CI/CD
   platform discussed above?
5. Regarding canary deployment: is it an existing client environment
   that includes all the client's services and receives real traffic,
   or is there a plan to set up a dedicated canary environment for our
   project? If it is an existing environment, what is the current
   deployment procedure?

## The client's answers

1. **Not a hard requirement**, but the preference is to align with
   their current practices since they are limited on the tooling they
   can use. They use **AWS CodePipeline**; documentation on the
   approach was offered (pending). *Unanswered half of our question:
   executor capacity for us, reachability of our AWS accounts and
   Databricks from those pipelines, and who operates the platform.*
2. **Free to propose** the structure that fits the project. Their own
   practice: **dev and stg in one AWS account, prod in a separate
   account**.
3. **No constraints.** Data sharing can be set up so that the dev and
   stg accounts have access to production data for model exploration
   and lab work.
4. **Terraform, state stored in S3 within the AWS account, deployments
   managed through CodePipeline.** No access to Terraform Cloud. The
   revised infra doc in this folder carries the detail (section 1a).
5. **Pending** — the contact will follow up on the canary-environment
   question.
