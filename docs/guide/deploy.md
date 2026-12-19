# Deploy beyond Kubernetes

This page deploys an Ashrigg image to Cloud Run, ECS on Fargate and Azure
Container Apps.

An Ashrigg image is an ordinary OCI image, so any platform that runs
containers from a registry runs it. Push it to the platform's registry, then
deploy it as you would any image. On Cloud Run:

```sh skip=needs-a-cloud
ashrigg push us-east1-docker.pkg.dev/my-project/my-repo/app:v1 .
gcloud run deploy app --image us-east1-docker.pkg.dev/my-project/my-repo/app:v1 \
  --port 8080 --region us-east1 --allow-unauthenticated
```

Each of the three platforms below was checked on 2026-11-22 and again
with a release candidate on 2026-12-10: Ashrigg's
python-hello example, and a Java (Spring Boot) example running as a non-root
`user:`, were pushed to the platform's registry, deployed, answered HTTP 200,
and stopped cleanly.

## Set the port and the user

The image's port is the `port:` in `ashrigg.yaml`; the platforms below
need it stated (`--port 8080`, `--target-port 8080`). An image built with
`user:` runs as that user, which all three accept.

## Deploy to Cloud Run

The commands are the ones above. Cloud Run pulls from Artifact Registry in
the same project with its own service agent, so the service needs no
registry credentials.

## Deploy to ECS on Fargate

Create the repository in ECR, then push to it:

```sh skip=needs-a-cloud
aws ecr create-repository --repository-name app
ashrigg push 123456789012.dkr.ecr.us-east-2.amazonaws.com/app:v1 .
```

`ashrigg push` reads ECR's credential helper
(`docker-credential-ecr-login`) from Docker's `config.json`, as for any
registry ([Push an image to a registry](push.md)). Then:

1. Register a task definition with:
   - `requiresCompatibilities: FARGATE`;
   - `networkMode: awsvpc`;
   - the image;
   - a port mapping for the image's port;
   - a task execution role that can pull from ECR
     (`AmazonECSTaskExecutionRolePolicy`).
2. Start it as a service or a task.

## Deploy to Azure Container Apps

```sh skip=needs-a-cloud
ashrigg push myregistry.azurecr.io/app:v1 .
az containerapp create --name app --resource-group my-group --environment my-env \
  --image myregistry.azurecr.io/app:v1 --target-port 8080 --ingress external \
  --registry-server myregistry.azurecr.io --registry-identity system
```

With `--registry-identity`, the app pulls through its managed identity,
which needs the `AcrPull` role on the registry.
