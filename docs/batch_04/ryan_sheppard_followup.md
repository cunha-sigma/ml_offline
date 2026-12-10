# Later messages from Ryan from the CICD questions


@Rodrigo_da Silva Cunha In terms of question 5, FW does not have a great way to test traffic. We can leverage there sandbox env, but due to limitations there UA doesn’t use it. I will brain storm some additional ways to mock traffic or route specific lines to the custom bidder (edited)

@Rodrigo_da Silva Cunha Here is one example of how we leverage Code Pipeline with ECS. It will look different for your team based on the tooling, I believe you are leveraging EKS. If this does not work let me know and feel free to suggest a different. I will work to set up a github connection on your AWS accounts in the mean time.

## Files shared

- `terraform_deployment_example.zip`: zip file with terraform deployment example how CodePipeliens are leveraged by the client