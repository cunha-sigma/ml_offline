# Questions from Sigma's Team regarding CICD and Environments

Hello team,

I am the ML Engineer working on Bidder Agent. We have some questions regarding CICD. @ryan_sheppard, can you help us with those?


1. CI/CD platform — are we required to use an existing CI/CD platform of yours (Jenkins or other), or may we propose the setup we think fits this project best? If there is a required or preferred platform, what does it come with: machines that run the jobs (and capacity for us), access from those machines to our AWS accounts and Databricks, and a team that operates the platform?
2. Environment structure — must we follow a mandated environment structure (e.g. dev/stg/prd), or can we propose the one that fits this project?
3. Data availability per environment — what are the policy constraints on data in each environment? In particular: can the dev environment access real production data so model exploration and lab work happen in dev rather than against prod?
4. For infrastructure, do you currently use a dedicated IaC platform (e.g. Terraform Cloud)? If not, would you prefer that we run our Terraform/Terragrunt deployments directly through the CI/CD platform discussed above?
5. Regarding Canary Deployment: is it an existing FW environment that includes all FW services and receives real traffic, or is there a plan to set up a dedicated canary environment for our project? If it’s an existing environment, what is the current deployment procedure?

# Answers from Ryan Sheppard

1. It’s not a hard requirement, but the preference would be to align with our current practices since we are limited on the tooling we can use. We leverage AWS Code Pipeline, I can send some documentation over on the approach
2. Feel free to propose a structure that best fits the project. We current create dev and stg in 1 aws account, and prod in a separate account.
3. No constraints for this. We can set up data sharing such that dev and stg accounts have access to production data for model exploration and lab work.
4. Attached below is our infra doc, we leverage terraform with the state stored within the AWS account and manage deployments through code pipeline. We do not have access to terraform cloud.
5. This is a good question, I can follow up on this

## Files shared by Ryan

- `./UA Arch Diagram - UA Infra (1).pdf`
- `./UA Infra + Data Context.md`