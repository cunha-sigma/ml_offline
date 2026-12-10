# API deployment pipeline on AWS

Start with [main.tf](main.tf) to see the environment settings and the ECR, CodeBuild, CodeDeploy, and CodePipeline module calls. The example uses one set of inputs and a distinct Terraform state per environment. [Sample production inputs](pipeline.tfvars.example)

## Inputs

- An active AWS CodeConnections connection with access to the GitHub repository.
- An S3 artifact bucket in the pipeline Region. The ECR module creates the private image repository.
- An existing ECS Fargate service with a `CODE_DEPLOY` deployment controller, an Application Load Balancer production listener, and two target groups for the same service. Seed the service and its first task definition before creating the pipeline.
- Existing CodePipeline, CodeBuild, and CodeDeploy service roles. CodePipeline needs access to the connection, the artifact bucket and the build project, plus the ECS blue/green deploy permissions and `iam:PassRole` for the task roles. CodeBuild needs connection access for full clone, log and artifact access, and ECR authorization, image push and `DescribeImages` permissions. CodeDeploy needs permissions to manage the service's ECS task sets and load balancer traffic. Grant KMS access to the relevant principals if the bucket or secrets use customer-managed keys. [AWS full-clone permissions](https://docs.aws.amazon.com/codepipeline/latest/userguide/tutorials-github-gitclone.html) · [AWS ECS blue/green action permissions](https://docs.aws.amazon.com/codepipeline/latest/userguide/action-reference-ECSbluegreen.html) · [AWS CodeDeploy ECS role](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/codedeploy_IAM_role.html)
- An API Dockerfile at the configured path and one ECS task definition template per environment in the application repository. Adapt `taskdef.json.example` to the service's task family, roles, health requirements, and resource settings. Keep `<IMAGE1_NAME>` in the API container's `image` field and match the container name and port in `target`. The example uses ECS runtime secret injection, which requires Secrets Manager access for the task execution role. [AWS ECS secret injection](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/secrets-envvar-secrets-manager.html)

| Environment | Default source branch | Automatic push filter | Manual approval |
| --- | --- | --- | --- |
| Development | `main` | Uses the source branch | `false` |
| Staging | `main` | `release/sprint-*` | `false` |
| Production | `main` | `release/sprint-*` | `true` |

The push filter controls automatic starts. The default source branch supplies the revision for a manual start without a source override. [AWS trigger behavior](https://docs.aws.amazon.com/codepipeline/latest/userguide/pipelines-triggers.html)

## Deployment artifacts

CodeBuild pushes the image to ECR under a commit-and-build tag. It publishes three files in a single CodePipeline artifact. `imageDetail.json` points to the image by digest, `taskdef.json` contains the task definition template, and `appspec.yaml` identifies the service container and port. The `CodeDeployToECS` action registers the revision from those files and starts the blue/green deployment. The example serializes executions with `QUEUED` and uses ECS task execution roles to retrieve secrets at runtime. [AWS ECS blue/green artifact contract](https://docs.aws.amazon.com/codepipeline/latest/userguide/action-reference-ECSbluegreen.html)

The sample Dockerfile path and task definition template path live in the root locals. The Dockerfile should build from the repository root without deployment credentials. The sample covers the API pipeline. [UA implementation walkthrough](../README.md)
