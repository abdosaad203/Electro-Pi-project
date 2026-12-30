# Microshop — DevOps and DevSecOps Documentation

## 1. Project Overview

Microshop is a microservices-based e-commerce application that provides user authentication, product management, order processing, and notifications through an API gateway.

This project focuses on containerization, infrastructure configuration, secrets management, private image distribution, and CI/CD automation.

Two deployment configurations are provided:

- Docker Compose for local development and integration testing.
- Kubernetes with Helm for container orchestration, scaling, and network isolation.

The implementation also integrates security scanning, automated dependency updates, and image publication to GitHub Container Registry (GHCR).

## 2. Architecture

```mermaid
flowchart TD
    Client[Browser] --> Gateway[API Gateway]

    Gateway --> User[User Service]
    Gateway --> Product[Product Service]
    Gateway --> Order[Order Service]
    Gateway --> Notification[Notification Service]

    Order --> Product

    User --> PostgreSQL
    Product --> PostgreSQL
    Order --> PostgreSQL
    Notification --> PostgreSQL

    Gateway --> Redis
    User --> Redis
    Product --> Redis
    Order --> Redis
    Notification --> Redis
```

### 2.1 Components

| Component | Port | Responsibility |
|---|---:|---|
| Gateway | 8080 | Serves the frontend and routes API requests |
| User Service | 3001 | Authentication and user management |
| Product Service | 3002 | Product catalog management |
| Order Service | 3003 | Order creation and processing |
| Notification Service | 3004 | Event consumption and notification processing |
| PostgreSQL | 5432 | Persistent application data |
| Redis | 6379 | Caching and event streams |

The gateway is the designated external entry point. Backend services and data stores communicate through internal networks.

PostgreSQL hosts four application databases within a single database instance:

| Database | Service |
|---|---|
| `users_db` | User Service |
| `products_db` | Product Service |
| `orders_db` | Order Service |
| `notifications_db` | Notification Service |

Redis provides caching and event-stream functionality.

The Order Service also communicates directly with the Product Service.

### 2.2 Network Exposure

In Docker Compose, the gateway is published on `127.0.0.1:8080`. Backend services, PostgreSQL, and Redis have no published host ports.

In Kubernetes, all seven services use the `ClusterIP` service type. Local access to the gateway is provided through port-forwarding. No public Ingress, NodePort, or LoadBalancer is configured.

Kubernetes NetworkPolicies define the permitted traffic between application components.

## 3. Design Decisions

| Decision | Rationale |
|---|---|
| Multi-stage Docker builds | Separate build dependencies from application runtime files |
| Minimal application runtime images | Reduce image size and exclude unnecessary tools, including npm |
| Non-root container execution | Reduce privileges available to application processes |
| Read-only root filesystems | Restrict writes to explicitly configured locations |
| Dropped Linux capabilities | Remove capabilities unnecessary for application execution |
| Health checks and probes | Detect startup and runtime failures and determine service readiness |
| Persistent storage | Preserve PostgreSQL and Redis data across container recreation |
| File-mounted secrets | Keep credentials outside source files and image build contexts |
| Private container registry | Restrict access to deployment images |
| Git commit SHA tags | Associate published application images with source revisions |
| Helm | Manage Kubernetes resources through reusable templates and values |
| Staged Kubernetes startup | Initialize databases and application data before increasing application replicas |

The application uses its existing business logic and health endpoints. Infrastructure changes are implemented through Dockerfiles, configuration files, Helm templates, and supporting scripts.

## 4. Project Structure

```text
.
├── .github/
│   ├── workflows/
│   │   └── ci-cd.yml
│   └── dependabot.yml
├── docs/
│   └── DOCUMENTATION.md
├── frontend/
├── helm/
│   └── microshop/
│       ├── Chart.yaml
│       ├── values.yaml
│       ├── values-scaled.yaml
│       └── templates/
│           ├── configmap.yaml
│           ├── deployments.yaml
│           ├── network-policies.yaml
│           ├── postgres.yaml
│           ├── redis.yaml
│           └── services.yaml
├── infra/
│   └── postgres/
│       └── init.sql
├── scripts/
│   ├── entrypoint.sh
│   ├── generate-secrets.sh
│   ├── run-local.sh
│   ├── scan-images.sh
│   ├── sync-shared.sh
│   └── test.sh
├── services/
│   ├── gateway/
│   ├── user-service/
│   ├── product-service/
│   ├── order-service/
│   └── notification-service/
├── shared/
├── tests/
├── .dockerignore
├── .gitignore
├── docker-compose.yml
└── README.md
```

Each application service has its own Dockerfile and npm dependency files. A separate Dockerfile is provided for the integration test runner.

The `.secrets/` directory is generated locally and is excluded from version control and Docker build contexts.

## 5. Docker Deployment

### 5.1 Prerequisites

- Git
- Docker Engine
- Docker Compose v2
- OpenSSL

The Docker configuration builds application images directly from the repository. Access to the private Microshop packages is not required for this deployment method.

### 5.2 Clone the Repository

```bash
git clone https://github.com/abdosaad203/Electro-Pi-project.git

cd Electro-Pi-project
```

Run the remaining project commands from the repository root.

### 5.3 Generate Application Secrets

```bash
./scripts/generate-secrets.sh
```

The script generates five random credentials and stores them in `.secrets/`.

Existing non-empty secret files are preserved. This prevents credentials from changing unintentionally between deployments.

### 5.4 Validate Docker Compose

```bash
docker compose config --quiet
```

A successful exit confirms that Docker Compose accepts the configuration.

### 5.5 Build and Start the Application

```bash
docker compose up -d --build --wait --wait-timeout 300
```

Docker Compose builds the five application images, starts PostgreSQL and Redis, and starts the application services according to their configured dependencies.

Health checks are used to determine service readiness.

The deployment uses the following image names:

| Component | Image |
|---|---|
| Gateway | `microshop/gateway:local` |
| User Service | `microshop/user-service:local` |
| Product Service | `microshop/product-service:local` |
| Order Service | `microshop/order-service:local` |
| Notification Service | `microshop/notification-service:local` |
| PostgreSQL | `postgres:17-trixie` |
| Redis | `redis:7.4-bookworm` |

The application services run on internal Docker networks. Only the gateway has a published host port.

### 5.6 Verify the Deployment

```bash
docker compose ps

curl -fsS http://localhost:8080/api/health
```

The expected result is seven running, healthy containers and an application health response with an overall status of `ok`.

The health response should also be checked for the individual service states.

Open the application at:

http://localhost:8080

Administrator account:

| Field | Value |
|---|---|
| Email | `admin@shop.local` |
| Password | Stored in `.secrets/admin_password` |

Read the generated password privately when signing in. Do not include the password in screenshots, logs, or committed documentation.

### 5.7 Run Integration Tests

```bash
docker compose --profile test run --rm --no-deps --build -T tests
```

The test container executes `scripts/test.sh` against the running application.

It runs inside the backend network and can access the required internal services, PostgreSQL, and Redis without publishing their ports on the host.

The integration suite covers application behavior, API health, and security-related checks.

The verified local test run completed with 21 passed tests and no failures.

Run integration tests against development data only, as the tests can modify application state.

Browser tests were not executed during the recorded verification.

### 5.8 Stop the Application

```bash
docker compose down
```

This removes the Compose containers and networks while preserving named volumes.

PostgreSQL and Redis data are retained unless their volumes are explicitly removed.

## 6. Private Container Registry

### 6.1 Registry Configuration

GitHub Container Registry is used to store private deployment images.

Registry namespace:

```text
ghcr.io/abdosaad203
```

Seven deployment packages were published:

| Package | Purpose |
|---|---|
| `microshop-gateway` | Gateway and frontend |
| `microshop-user-service` | User Service |
| `microshop-product-service` | Product Service |
| `microshop-order-service` | Order Service |
| `microshop-notification-service` | Notification Service |
| `microshop-postgres` | PostgreSQL |
| `microshop-redis` | Redis |

The first published deployment images use the following Git commit SHA tag:

```text
f70d601a98d4d147ddb67ad37e0f0911d502998a
```

The five application images were built from the project source. PostgreSQL and Redis were mirrored from their upstream images.

All seven packages were configured as private.

[Needs verification: Confirm package visibility and available image tags at the time of submission.]

### 6.2 Docker Authentication

Authenticate to GHCR using a GitHub personal access token with the required package permissions:

```bash
docker login ghcr.io -u abdosaad203
```

Enter the token when prompted for the password.

Pull the published gateway image:

```bash
docker pull ghcr.io/abdosaad203/microshop-gateway:f70d601a98d4d147ddb67ad37e0f0911d502998a
```

Authenticated Docker access to the private gateway image was verified during local testing.

### 6.3 Image Tagging

Application images published by the CI workflow are tagged using `GITHUB_SHA`, which identifies the source commit associated with the workflow run.

The PostgreSQL and Redis images retain their previously published tags in the Helm values.

Updating an application image tag does not automatically change the database image tags.

SHA-based tags provide traceability between source revisions and container images. They are not a substitute for digest pinning or registry-side tag immutability.

### 6.4 Registry Permissions

The repository is granted the following GitHub Actions package permissions:

| Packages | Required Permission |
|---|---|
| Five application packages | Write |
| PostgreSQL and Redis packages | Read |

Write access is required to publish application images. Read access is sufficient for deployment and vulnerability testing of the existing database images.

The workflow uses GitHub's automatically generated `GITHUB_TOKEN` for registry authentication.

Local Kubernetes deployments use a separate registry credential with read access.

## 7. Kubernetes Deployment

### 7.1 Prerequisites

- Docker
- Kubernetes or k3d
- kubectl
- Helm
- OpenSSL
- Authorized access to the private GHCR packages

The local development environment uses a single-node k3d cluster running K3s.

The Helm chart contains all seven application and data-store components.

The following instructions describe deployment into a new local environment. Existing clusters, namespaces, secrets, and Helm releases should be inspected before running creation commands again.

### 7.2 Create the Local Cluster

For a new environment:

```bash
k3d cluster create microshop \
    --image rancher/k3s:v1.35.12-k3s1 \
    --servers 1 \
    --agents 0 \
    --api-port 127.0.0.1:6550 \
    --k3s-arg "--disable=traefik@server:0" \
    --k3s-arg "--disable=servicelb@server:0" \
    --k3s-arg "--disable=metrics-server@server:0" \
    --kubeconfig-update-default=false \
    --kubeconfig-switch-context=false \
    --wait
```

Traefik, ServiceLB, and Metrics Server are disabled because they are not required for this local deployment.

If the cluster already exists, use it instead of creating another cluster.

### 7.3 Configure Cluster Access

```bash
mkdir -p "$HOME/.kube"

k3d kubeconfig get microshop \
    > "$HOME/.kube/microshop-k3d.yaml"

chmod 600 "$HOME/.kube/microshop-k3d.yaml"

export KUBECONFIG="$HOME/.kube/microshop-k3d.yaml"

kubectl get nodes

kubectl get storageclass
```

The dedicated kubeconfig separates this development cluster from other Kubernetes environments.

Verify that the active context is `k3d-microshop` before executing deployment commands. Do not use an unrelated staging or production context.

The local cluster uses the `local-path` storage class.

### 7.4 Create the Namespace and Application Secrets

Generate the secrets if they do not already exist:

```bash
./scripts/generate-secrets.sh
```

Create the namespace:

```bash
kubectl create namespace microshop
```

Create the Kubernetes Secret:

```bash
kubectl -n microshop create secret generic microshop-secrets \
    --from-file=postgres_password=.secrets/postgres_password \
    --from-file=redis_password=.secrets/redis_password \
    --from-file=jwt_secret=.secrets/jwt_secret \
    --from-file=internal_token=.secrets/internal_token \
    --from-file=admin_password=.secrets/admin_password
```

These commands are intended for a new namespace.

Do not replace existing database credentials without considering the credentials already stored in persistent database data.

### 7.5 Configure Registry Authentication

Create a Kubernetes registry Secret using a GitHub token with read access to the private packages.

```bash
(
    set -euo pipefail
    set +x
    umask 077

    config=$(mktemp)

    trap 'rm -f "$config"' EXIT

    read -r -s -p "GHCR read-only PAT: " token
    printf '\n'

    test -n "$token"

    auth=$(printf '%s:%s' 'abdosaad203' "$token" | base64 -w0)

    unset token

    printf '{"auths":{"ghcr.io":{"auth":"%s"}}}\n' "$auth" \
        > "$config"

    unset auth

    kubectl -n microshop create secret generic microshop-ghcr \
        --type=kubernetes.io/dockerconfigjson \
        --from-file=.dockerconfigjson="$config"
)
```

The Helm chart references `microshop-ghcr` through `imagePullSecrets`.

The token is entered without being displayed in the terminal. The temporary registry configuration is removed when the command finishes.

Verify that both required Secrets exist:

| Secret | Type | Expected Keys |
|---|---|---:|
| `microshop-secrets` | `Opaque` | 5 |
| `microshop-ghcr` | `kubernetes.io/dockerconfigjson` | 1 |

Secret values should not be printed during verification.

### 7.6 Validate the Helm Chart

```bash
helm lint helm/microshop

helm template microshop helm/microshop \
    --namespace microshop
```

The chart renders 26 Kubernetes resources:

| Resource | Count |
|---|---:|
| Deployments | 7 |
| Services | 7 |
| NetworkPolicies | 9 |
| PersistentVolumeClaims | 2 |
| ConfigMaps | 1 |
| Total | 26 |

Helm linting, server-side Kubernetes validation, and Kubeconform validation passed during local testing.

These checks validate configuration and schema compatibility; they do not establish that the application can complete startup.

### 7.7 Deploy PostgreSQL and Redis

```bash
helm upgrade --install microshop helm/microshop \
    --namespace microshop \
    --set appReplicas=0 \
    --wait \
    --timeout 10m
```

Setting `appReplicas=0` keeps the five application deployments scaled down while PostgreSQL and Redis initialize.

The database deployments remain configured with one replica each.

This startup sequence reduces application restart loops while their dependencies are unavailable.

Continue only after PostgreSQL and Redis are ready.

### 7.8 Deploy Application Services

```bash
helm upgrade microshop helm/microshop \
    --namespace microshop \
    --reuse-values \
    --set appReplicas=1 \
    --wait \
    --timeout 10m
```

Application services initially run with one replica each.

The initialization sequence avoids concurrent database migration and seed operations during the first deployment.

Once the services are ready and application initialization has completed, the stateless services can be scaled.

### 7.9 Scale Stateless Services

```bash
helm upgrade microshop helm/microshop \
    --namespace microshop \
    --reuse-values \
    -f helm/microshop/values-scaled.yaml \
    --wait \
    --timeout 10m
```

The `values-scaled.yaml` file contains:

```yaml
appReplicas: 2
```

The target deployment configuration is:

| Component | Replicas |
|---|---:|
| Gateway | 2 |
| User Service | 2 |
| Product Service | 2 |
| Order Service | 2 |
| Notification Service | 2 |
| PostgreSQL | 1 |
| Redis | 1 |
| Total | 12 |

The two-replica configuration was verified through Helm rendering.

[Needs verification: Confirm that all 12 pods become ready during a complete Kubernetes deployment.]

### 7.10 Verify Kubernetes Resources

```bash
kubectl -n microshop get deployments

kubectl -n microshop get pods

kubectl -n microshop get services

kubectl -n microshop get pvc

kubectl -n microshop get networkpolicies
```

The expected deployment state is:

- Seven deployments with the configured replica counts available.
- Twelve ready pods after scaling.
- Seven `ClusterIP` services.
- Two bound PersistentVolumeClaims.
- Nine NetworkPolicies.

A Helm release with the status `deployed` indicates that the release resources were submitted successfully. Application readiness must be verified separately.

### 7.11 Access the Gateway

Start local port-forwarding:

```bash
kubectl -n microshop port-forward \
    --address 127.0.0.1 \
    service/gateway 8080:8080
```

From another terminal:

```bash
curl -fsS http://127.0.0.1:8080/api/health
```

The expected overall application health status is `ok`, with all individual service health checks passing.

The frontend is accessible at:

http://localhost:8080

If the Docker Compose gateway or another process already uses port 8080, resolve that port conflict before starting port-forwarding.

[Needs verification: Complete Kubernetes gateway access and application health testing.]

## 8. Kubernetes Configuration and Security

### 8.1 Workload Configuration

The Helm chart configures:

- Startup, readiness, and liveness probes.
- CPU and memory requests and limits.
- Configurable application replica counts.
- Non-root container execution.
- Read-only root filesystems.
- Dropped Linux capabilities.
- Disabled privilege escalation.
- `RuntimeDefault` seccomp profiles.
- Disabled automatic service account token mounting.

Application startup and liveness probes use TCP checks. Application readiness probes use the existing `/health` endpoints.

PostgreSQL and Redis use service-specific readiness checks.

### 8.2 NetworkPolicies

Network traffic is restricted through a default-deny policy and explicit allow rules.

| Source | Permitted Destination |
|---|---|
| Gateway | User, Product, Order, and Notification Services |
| Gateway | Redis |
| User Service | PostgreSQL and Redis |
| Product Service | PostgreSQL and Redis |
| Order Service | Product Service, PostgreSQL, and Redis |
| Notification Service | PostgreSQL and Redis |
| Application services | Kubernetes DNS |

The rules restrict connections to the required destination services and ports.

The NetworkPolicy controller was tested using two temporary pods:

| Test | Observed Result |
|---|---|
| Connectivity before applying policies | Allowed |
| Connectivity after applying default-deny | Blocked |
| Connectivity after adding an explicit allow rule | Allowed |

The temporary resources were removed after the test.

This confirms that the local cluster enforces NetworkPolicies. It does not independently verify every application-specific traffic rule.

[Needs verification: Test permitted and prohibited connections between the deployed Microshop services.]

### 8.3 Persistent Storage

PostgreSQL and Redis use separate PersistentVolumeClaims.

| Component | PVC | Capacity | Access Mode |
|---|---|---:|---|
| PostgreSQL | `postgres-data` | 1 GiB | ReadWriteOnce |
| Redis | `redis-data` | 512 MiB | ReadWriteOnce |

Both PVCs use the `local-path` storage class.

PostgreSQL initializes the four application databases through the configured initialization SQL.

Redis is configured with authenticated access and append-only persistence.

Both database deployments use the `Recreate` strategy to avoid overlapping database replicas during normal deployment updates.

The two PVCs reached the `Bound` state during local deployment.

[Needs verification: Confirm data retention across database pod recreation.]

Local-path storage is node-dependent and does not provide replicated storage or node-level high availability.

## 9. Secrets Management

### 9.1 Application Secrets

The project manages five application credentials:

| Secret | Purpose |
|---|---|
| `postgres_password` | PostgreSQL authentication |
| `redis_password` | Redis authentication |
| `jwt_secret` | JWT signing |
| `internal_token` | Internal service authentication |
| `admin_password` | Administrator authentication |

The `scripts/generate-secrets.sh` script uses OpenSSL to generate 32 random bytes for each credential, encoded as 64 hexadecimal characters.

The values are stored in separate files under `.secrets/`.

### 9.2 Docker Secrets

Docker Compose mounts the required credentials as files under `/run/secrets`.

The application entrypoint reads the secret files and supplies the corresponding runtime configuration to each service.

PostgreSQL reads its password through the configured password-file mechanism.

Redis reads its password from a mounted secret and generates its runtime configuration.

Credentials are not supplied as literal values in the Docker Compose configuration.

### 9.3 Kubernetes Secrets

Kubernetes uses the `microshop-secrets` Secret to store application credentials.

Each workload mounts only the secret files required by that component.

Registry authentication is handled separately by `microshop-ghcr`.

The Helm chart references existing Secrets rather than embedding credential values in its templates or values files.

Kubernetes Secret data is base64-encoded. Base64 encoding alone does not provide encryption at rest.

### 9.4 Source Control and Image Protection

The `.secrets/` directory is excluded through `.gitignore` and `.dockerignore`.

The generated credential values were checked against staged Git content before commits.

Gitleaks was also executed against the available local Git history. The recorded scan covered five commits and reported no detected leaks.

These checks reduce the risk of accidental credential exposure but do not constitute proof that every historical Git object or container image layer is free of secrets.

The CI workflow includes an additional image secret-scanning step.

[Needs verification: Complete the CI image secret scan and repeat the Git history scan against the final submission commit.]

### 9.5 Production Recommendations

A production deployment should use an external secrets management system, such as HashiCorp Vault integrated with External Secrets Operator.

This would centralize credential management and reduce reliance on manually created secret files.

Additional production considerations include:

- Kubernetes Secret encryption at rest.
- Least-privilege RBAC.
- Credential rotation procedures.
- Separate database users and permissions for individual services.
- Short-lived registry credentials.
- Auditing and monitoring of secret access.

These are recommendations and are not implemented as part of the current project.

## 10. CI/CD Pipeline

The CI/CD pipeline is defined in `.github/workflows/ci-cd.yml`.

It runs on push, pull request, and manual workflow dispatch events
using GitHub-hosted Ubuntu 24.04 runners.

### Pipeline Stages

| Job | Responsibility |
|---|---|
| Security and Configuration Checks | Gitleaks, Hadolint, CodeQL, Helm and Kubeconform validation |
| Build, Test, Scan and Publish | Dependency scanning, Docker builds, integration tests, image scanning and GHCR publication |
| Kubernetes Deployment | Manual deployment, replica scaling and application health verification |
| Vulnerability Gate Test | Independent negative test using a previously identified vulnerable image |

The main jobs are connected using the GitHub Actions `needs` keyword.
A failed prerequisite job prevents dependent jobs from running.

### Pipeline Flow

### 10.2 Pipeline Flow

```mermaid
flowchart TD
    Source[Push or Pull Request] --> Security[Security Checks]
    Security --> Build[Build Docker Images]
    Build --> Tests[Integration Tests]
    Tests --> Scan[Image Security Gate]

    Scan -->|Pass on main| Registry[Private GHCR]
    Scan -->|Fail| Block[Block Publication]

    Registry --> Manual[Manual Deployment]
    Manual --> Kubernetes[Kubernetes Cluster]
    Kubernetes --> Health[Health Verification]
```

The CI job performs the following operations:

1. Checkout the repository.
2. Scan the Git history using Gitleaks.
3. Lint Dockerfiles using Hadolint.
4. Analyze application source code using CodeQL.
5. Scan application dependencies using Trivy.
6. Render and validate Kubernetes manifests using Helm and Kubeconform.
7. Generate temporary application credentials.
8. Build the application images and start Docker Compose.
9. Verify application health.
10. Run the integration test suite.
11. Scan the application images for vulnerabilities.
12. Scan the application images for embedded secrets.
13. Authenticate to GHCR and publish application images when the required conditions are satisfied.
14. Stop the test stack and clean up registry authentication.

The publication steps run on `main` for eligible push and manual deployment events. They are skipped for pull requests.

### 10.3 Image Vulnerability Gate

The workflow uses the existing image-scanning script:

```text
scripts/scan-images.sh
```

The script scans the five application images using Trivy.

Its vulnerability policy is configured to report fixable vulnerabilities with severity levels of `HIGH` and `CRITICAL`.

The relevant scanner options are:

```text
--severity HIGH,CRITICAL
--ignore-unfixed
--exit-code 10
```

When Trivy detects vulnerabilities matching this policy, the script returns a non-zero exit status.

A failed scan prevents the subsequent image publication steps from running.

The workflow publishes the same locally built application images that were tested and scanned. It does not rebuild them between scanning and publication.

### 10.4 Credentials and Permissions

The CI/CD workflow uses `secrets.GITHUB_TOKEN` for GHCR authentication.

The five application credentials are generated at runtime for each test or deployment environment.

No application passwords or personal access token values are hardcoded in the workflow.

The workflow explicitly requests the permissions required for source access, package publication, package retrieval, and security result submission.

The CI job has package-write permission, while publication is restricted by event and branch conditions. Separating package publication into a dedicated, more narrowly privileged job is a possible future improvement.

### 10.5 Manual Workflow Modes

Open the repository's GitHub Actions page:

https://github.com/abdosaad203/Electro-Pi-project/actions

Select **Microshop CI/CD**, choose **Run workflow**, and select the `main` branch.

The workflow provides two manual modes:

| Mode | Behavior |
|---|---|
| `deploy` | Build, test, scan, publish, and deploy the application |
| `test-security-gate` | Scan a previously identified vulnerable PostgreSQL image |

The vulnerability-gate test runs independently of the normal application build.

### 10.6 Kubernetes Deployment Job

The manual `deploy` mode runs the CI job before starting the deployment job.

After CI succeeds, the deployment job:

1. Installs the required Kubernetes tools.
2. Creates a temporary single-node k3d cluster.
3. Generates application credentials.
4. Creates the application and registry Secrets.
5. Deploys PostgreSQL and Redis.
6. Deploys the five application services with one replica each.
7. Scales the application services to two replicas each.
8. Verifies Kubernetes resources and gateway health.
9. Removes the temporary cluster.

The five application images use the commit SHA associated with the workflow run. PostgreSQL and Redis retain the published image tags configured in Helm.

The deployment environment is temporary and exists only for the duration of the workflow. It is intended to verify deployment and integration behavior, not to provide a persistent production environment.

[Needs verification: Complete a successful manual Kubernetes deployment through GitHub Actions.]

### 10.7 Negative Security Gate Test

The `test-security-gate` mode scans the previously published PostgreSQL image using its recorded digest:

```text
ghcr.io/abdosaad203/microshop-postgres@sha256:bab97048e72a0b16e17189a01ea8a9f1b46b8299a42babc0fba699ddd2cf726a
```

This image previously produced fixable HIGH and CRITICAL vulnerability findings.

The expected result is a failed workflow caused by the vulnerability-scanning policy.

A failure caused by registry authentication, network connectivity, or scanner initialization does not demonstrate that the vulnerability gate works.

Because vulnerability database contents can change, the current scan result must be checked before treating the test as successful evidence of enforcement.

[Needs verification: Execute the negative security-gate workflow and confirm the reason for its failure.]

## 11. Security Tooling

### 11.1 Tools and Policies

| Tool | Purpose | Configured Policy |
|---|---|---|
| Gitleaks | Detect credentials in Git history | Findings fail CI |
| Trivy Image | Detect known container image vulnerabilities | Fixable HIGH and CRITICAL findings fail CI |
| Trivy Filesystem | Detect dependency vulnerabilities | Report findings |
| Trivy Secret | Detect embedded secrets in application images | Findings fail CI |
| Hadolint | Review Dockerfile practices | Errors fail CI; warnings are reported |
| CodeQL | Static application security analysis | Submit findings to GitHub Code Scanning |
| Kubeconform | Validate Kubernetes resource schemas | Invalid resources fail CI |
| Dependabot | Propose dependency updates | Weekly update checks |

Actionlint is used locally to validate GitHub Actions workflow syntax, expressions, and embedded shell scripts.

### 11.2 Gitleaks

Gitleaks scans the available Git history for patterns associated with passwords, API keys, tokens, and other credentials.

Redaction is enabled to prevent detected credential values from being displayed in scan output.

The recorded local scan examined five commits and reported no detected leaks.

### 11.3 Trivy Image Scanning

The five application images can be scanned locally using:

```bash
./scripts/scan-images.sh \
    microshop/gateway:local \
    microshop/user-service:local \
    microshop/product-service:local \
    microshop/order-service:local \
    microshop/notification-service:local
```

The script uses the `microshop_trivy_cache` Docker volume to preserve the vulnerability database between scans.

All five application images passed the recorded local scan for fixable HIGH and CRITICAL vulnerabilities.

This result applies to the images and vulnerability database available at the time of that scan.

The CI workflow repeats vulnerability scanning on newly built application images before publication.

### 11.4 Trivy Dependency Scanning

Trivy scans npm dependency information from the project's `package-lock.json` files.

The dependency-scanning step is configured with `--exit-code 0` so vulnerability findings are reported without independently blocking publication.

The application image vulnerability gate remains mandatory.

The recorded local dependency scan used a previously downloaded vulnerability database and examined six lockfiles:

| Lockfile | HIGH/CRITICAL Findings |
|---|---:|
| `services/gateway/package-lock.json` | 0 |
| `services/user-service/package-lock.json` | 0 |
| `services/product-service/package-lock.json` | 0 |
| `services/order-service/package-lock.json` | 0 |
| `services/notification-service/package-lock.json` | 0 |
| `tests/package-lock.json` | 0 |

The local scan was performed offline using cached vulnerability information. Its results do not establish the absence of vulnerabilities disclosed after the database was downloaded.

### 11.5 Hadolint

Hadolint checks Dockerfiles for configuration errors and deviations from recommended Dockerfile practices.

The workflow uses the following failure threshold:

```text
--failure-threshold error
```

All six Dockerfiles passed this threshold during local testing.

The five application Dockerfiles produced `DL3008` warnings concerning unpinned package versions in `apt-get install` commands.

The warnings remain visible in the lint output and do not block CI under the configured policy.

### 11.6 CodeQL

CodeQL performs static analysis of JavaScript and TypeScript source code to identify potential security weaknesses.

The workflow uses CodeQL initialization and analysis actions, with results submitted to GitHub Code Scanning.

CodeQL is configured but has not completed a verified workflow execution.

[Needs verification: Confirm successful CodeQL analysis and review the resulting security alerts.]

### 11.7 Kubernetes Manifest Validation

Kubeconform validates the Kubernetes manifests generated by Helm against Kubernetes API schemas.

The workflow enables strict validation using Kubernetes schema version `1.35.0`.

The recorded local validation returned:

```text
Summary: 26 resources found parsing stdin - Valid: 26, Invalid: 0, Errors: 0, Skipped: 0
```

Schema validation does not replace runtime checks, network policy testing, or application health verification.

### 11.8 Dependabot

Configuration file:

```text
.github/dependabot.yml
```

Dependabot is configured to check the following ecosystems weekly:

| Ecosystem | Scope |
|---|---|
| npm | Five application services and the integration test dependencies |
| Docker | Application and test Dockerfiles |
| Docker Compose | Images referenced by the Compose configuration |
| GitHub Actions | Workflow action versions |

Updates are proposed through pull requests so they can be reviewed and tested before merging.

Dependabot alerts, security updates, and version updates were enabled in the repository settings.

Four Dependabot update jobs were observed in the GitHub Actions queue.

[Needs verification: Confirm that the Dependabot update jobs complete successfully.]

## 12. Docker Compose vs. Kubernetes

| Feature | Docker Compose | Kubernetes |
|---|---|---|
| Deployment configuration | Docker Compose YAML | Helm chart and Kubernetes manifests |
| Deployment environment | Single Docker host | Kubernetes cluster |
| Service discovery | Docker network DNS | Kubernetes Services and DNS |
| Scaling | Manual container scaling | Deployment replica management |
| Networking | Internal Docker networks | Services and NetworkPolicies |
| Secrets | File-mounted Docker Compose secrets | Kubernetes Secret volumes |
| Health monitoring | Container health checks | Startup, readiness, and liveness probes |
| Persistent storage | Named Docker volumes | PersistentVolumeClaims |
| Resource management | Container resource configuration | CPU and memory requests and limits |
| Application updates | Container recreation | Deployment rollouts |
| Registry authentication | Docker login | `imagePullSecrets` |
| Gateway access | Published localhost port | Local port-forwarding |
| Operational complexity | Lower | Higher |

Docker Compose provides the simpler environment for local development and integration testing.

Kubernetes adds declarative workload management, replica control, service discovery, and more granular network restrictions.

The current single-node Kubernetes configuration does not provide node-level high availability, regardless of the number of application replicas.

## 13. Verification Results

The following tables distinguish observed test results from configuration-only checks and pending execution.

### 13.1 Docker and Registry

| Verification | Observed Result |
|---|---|
| Docker Compose startup | Seven containers reached a healthy state |
| Gateway application health | Overall status `ok` during the verified run |
| API integration tests | 21 passed, 0 failed |
| Published GHCR deployment packages | 7 |
| Private package configuration | Verified during initial publication |
| Authenticated Docker image pull | Successful |
| Browser integration tests | Not executed |
| Separate manual administrator login | Pending |

### 13.2 Kubernetes

| Verification | Observed Result |
|---|---|
| Local k3d cluster | Created successfully |
| Helm lint | Passed |
| Rendered Kubernetes resources | 26 |
| Server-side resource validation | 26 resources accepted |
| Kubernetes Secret creation | Successful |
| Registry Secret authentication | Verified |
| Private application image pulls | All five application images verified |
| NetworkPolicy controller enforcement | Passed using temporary test pods |
| PersistentVolumeClaim provisioning | 2/2 Bound |
| PostgreSQL startup | Ready after local image import |
| Redis startup | Incomplete at the last recorded check |
| Full application readiness | Pending |
| Two-replica application configuration | Verified through Helm rendering |
| Actual scaled deployment | Pending |
| Persistent data retention | Pending |
| Gateway port-forward and application health | Pending |

### 13.3 Security and CI/CD

| Verification | Observed Result |
|---|---|
| Generated credential value checks | Passed before the recorded commits |
| Gitleaks | Five commits scanned; no detected leaks |
| Hadolint | Six Dockerfiles passed the configured threshold |
| Trivy application image scan | Five images passed the previous fixable HIGH/CRITICAL scan |
| Trivy dependency scan | Six lockfiles; no HIGH/CRITICAL findings using cached data |
| PostgreSQL image scan | 29 HIGH and 1 CRITICAL fixable findings in the recorded scan |
| Kubeconform | 26 valid, 0 invalid, 0 errors, 0 skipped |
| Actionlint | Passed |
| CodeQL execution | Pending |
| CI image secret scanning | Pending |
| GitHub Actions execution | Awaiting runner allocation at the last recorded check |
| CI publication of newly built images | Pending |
| Negative vulnerability-gate workflow | Pending |
| Manual Kubernetes deployment workflow | Pending |
| Dependabot | Configured and update jobs queued |

These results apply to the recorded test executions. They should be updated when additional verification is completed.

## 14. Known Limitations

### 14.1 PostgreSQL Vulnerabilities

The recorded Trivy scan of the PostgreSQL image reported 29 HIGH and 1 CRITICAL fixable vulnerabilities associated with its `gosu` binary and Go standard library.

The upstream PostgreSQL image was mirrored into the private registry without modification.

The mandatory CI publication gate currently applies to the five application images built by the project. The existing PostgreSQL and Redis deployment packages are outside that publication gate.

The PostgreSQL findings remain a documented security risk. A successful application image scan must not be interpreted as approval of every deployment image.

A patched PostgreSQL image should be evaluated and rescanned before production use.

[Needs verification: Confirm the current vulnerability status of the PostgreSQL image using an updated vulnerability database.]

### 14.2 Local Kubernetes Startup

The local Kubernetes cluster successfully pulled all five private application images.

PostgreSQL and Redis image downloads were delayed during deployment. Their images were subsequently imported from the local Docker image store into k3d.

The local Helm release was updated to use `IfNotPresent` as its image pull policy, allowing the imported images to be used.

PostgreSQL eventually reached the ready state. The Redis pod remained in a terminating state at the last recorded check.

The five application deployments were temporarily scaled down while database startup was investigated.

Consequently, full Kubernetes application readiness, gateway health, persistence, and runtime scaling have not been verified.

The local image imports demonstrate image availability within the cluster, not successful remote pulls of the two database images through Kubernetes registry authentication.

### 14.3 GitHub Actions Execution

A runner-allocation delay affected CI/CD testing beginning on December 30, 2026.

The original workflow run remained queued. After correcting the Hadolint execution command, making the Kubeconform entrypoint explicit, and addressing an Actionlint warning, the updated workflow passed local Actionlint validation.

The corrected workflow was committed and pushed successfully:

```text
8404335
```

The replacement workflow was also awaiting runner allocation at the last recorded check.

GitHub incident reference:

https://www.githubstatus.com/incidents/7tc25rmr251l

The local validation results do not establish successful remote CI/CD execution.

[Needs verification: Confirm the final status of the corrected GitHub Actions run, the negative security-gate test, and the manual deployment.]

### 14.4 Historical Credentials and Secret Verification

The original project contained demonstration credentials in its historical source.

The identified demonstration values were removed from the current application configuration and replaced with generated credentials.

Gitleaks reported no detected leaks in the recorded local history scan. However, pattern-based secret scanning does not establish that every historical value was removed or that every container image layer is free of credentials.

A complete secret-verification result remains dependent on the final Git history audit and CI image secret-scanning step.

### 14.5 Infrastructure and Application Limitations

- PostgreSQL uses a shared application database user rather than separate, least-privileged database accounts.
- The local Kubernetes environment uses single-node, node-dependent storage.
- Database replication and automatic database failover are not implemented.
- Application initialization requires a staged startup before increasing replica counts.
- Kubernetes application-specific network isolation has not been fully tested.
- Browser integration tests were not executed.
- The manual Kubernetes deployment workflow creates a temporary cluster rather than maintaining a persistent deployment environment.

## 15. Repository and Submission

### Source Repository

https://github.com/abdosaad203/Electro-Pi-project

### GitHub Actions

https://github.com/abdosaad203/Electro-Pi-project/actions

### Documentation

```text
docs/DOCUMENTATION.md
```

### Verification Evidence

The submission evidence should include the following recorded results:

| Evidence | Status |
|---|---|
| Docker Compose containers and application health | Verified locally |
| API integration tests | Verified locally |
| Private GHCR packages and SHA tags | Verified during initial publication |
| Gitleaks scan | Verified locally |
| Hadolint scan | Verified locally |
| Trivy application image and dependency reports | Verified locally |
| PostgreSQL vulnerability report | Recorded |
| Helm and Kubeconform validation | Verified locally |
| Kubernetes NetworkPolicy enforcement test | Verified locally |
| Kubernetes persistent volume provisioning | Verified locally |
| Complete Kubernetes application deployment | Pending |
| Successful GitHub Actions workflow | Pending |
| Failed vulnerability-gate workflow | Pending |
| Successful manual Kubernetes deployment | Pending |
| Dependabot update execution | Pending |

[Needs verification: Confirm the final repository revision and update pending verification results before submission. The saved 710-line local documentation file was not available for direct comparison; this revision is based on the complete documentation draft supplied in the conversation.]