# Microshop — DevOps and DevSecOps Documentation

## 1. Project Overview

Microshop is a microservices-based e-commerce application with five Node.js services, a browser frontend, PostgreSQL and Redis. The project provides two deployment methods: Docker Compose for local development and integration testing, and Kubernetes with Helm for workload orchestration and scaling.

The public repository is a fork of `mennakamel25/Micro-service-project-route`. Application and database deployment images are stored in private GitHub Container Registry (GHCR) packages.

GitHub Actions automates configuration checks, building, integration tests, security scanning and publication. Kubernetes deployment and negative vulnerability-gate testing are available through separate manual workflow modes.

## 2. Architecture

```mermaid
flowchart TD
    Browser[Browser] --> Gateway[API Gateway and frontend]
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

| Component | Port | Responsibility | Database |
|---|---:|---|---|
| Gateway | 8080 | Frontend, API routing, authentication checks and aggregate health | — |
| User Service | 3001 | Authentication and user management | `users_db` |
| Product Service | 3002 | Product catalog and stock management | `products_db` |
| Order Service | 3003 | Order processing | `orders_db` |
| Notification Service | 3004 | Event consumption and notifications | `notifications_db` |
| PostgreSQL | 5432 | Relational data for the four backend services | Four databases in one instance |
| Redis | 6379 | Cache, rate limiting and event streams | — |

The gateway is the designated external entry point. The Order Service also communicates directly with the Product Service. Redis Streams carries events consumed by the Notification Service.

Docker Compose publishes only the gateway on `127.0.0.1:8080`. Kubernetes uses seven `ClusterIP` services and local gateway port-forwarding. No public Ingress, NodePort or LoadBalancer is configured.

## 3. Design Decisions

| Decision | Rationale |
|---|---|
| Multi-stage Docker builds | Separate build dependencies from application runtime files |
| Minimal runtime images | Use Debian slim and the Node runtime without npm in the five application images |
| Non-root execution | Restrict process privileges; application containers use UID/GID 1000 and the data stores use UID/GID 999 |
| Read-only root filesystems, dropped capabilities and no privilege escalation | Restrict writable paths and unnecessary privileges |
| Health checks and Kubernetes probes | Determine readiness and detect startup or runtime failures |
| Persistent storage | Retain database data across normal container recreation |
| File-mounted secrets | Keep credential values outside source files, build contexts and literal deployment configuration |
| Private GHCR packages and Git SHA tags | Control registry access and identify source revisions |
| Helm and staged initialization | Manage deployment configuration and initialize data before scaling application replicas |

The deployment uses the existing application business logic and 21-test integration suite. The DevOps implementation is maintained through infrastructure configuration, scripts, repository ignore rules, the workflow and documentation.

## 4. Project Structure

```text
.
├── .github/
│   ├── workflows/ci-cd.yml
│   └── dependabot.yml
├── docs/DOCUMENTATION.md
├── frontend/
├── helm/microshop/
│   ├── Chart.yaml
│   ├── values.yaml
│   ├── values-scaled.yaml
│   └── templates/
│       ├── configmap.yaml
│       ├── deployments.yaml
│       ├── network-policies.yaml
│       ├── postgres.yaml
│       ├── redis.yaml
│       └── services.yaml
├── infra/postgres/init.sql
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
├── shared/lib/
├── tests/
│   ├── Dockerfile
│   ├── e2e.test.js
│   ├── ui.test.js
│   ├── package.json
│   └── package-lock.json
├── .dockerignore
├── .gitignore
├── docker-compose.yml
└── README.md
```

Each service has its own Dockerfile, npm manifest and lockfile. The test runner has a separate Dockerfile. Shared libraries are copied into the service directories; if the shared source is edited, run `bash scripts/sync-shared.sh` and review the changes.

The generated `.secrets/` and default legacy runtime directory `.local-run/` are excluded from Git and the Docker build context, along with local environment files and dependency directories.

## 5. Docker Deployment

### 5.1 Prerequisites

Git, Docker Engine, Docker Compose v2 with `--wait` support, Bash, OpenSSL and curl are required. Compose builds the application images from source, so it does not require access to the private Microshop application packages. Access to upstream images and npm dependencies is required unless already cached.

### 5.2 Clone and generate secrets

```bash
git clone https://github.com/abdosaad203/Electro-Pi-project.git
cd Electro-Pi-project
./scripts/generate-secrets.sh
```

Run project commands from the repository root. The generator creates five random credentials and preserves existing non-empty secret files. Do not regenerate credentials for an initialized database without planning credential rotation.

### 5.3 Validate, build and start

```bash
docker compose config --quiet
docker compose up -d --build --wait --wait-timeout 300
```

Compose builds the five application images and starts PostgreSQL and Redis. The configured dependencies and health checks control the startup sequence.

| Component | Image |
|---|---|
| Gateway | `microshop/gateway:local` |
| User Service | `microshop/user-service:local` |
| Product Service | `microshop/product-service:local` |
| Order Service | `microshop/order-service:local` |
| Notification Service | `microshop/notification-service:local` |
| PostgreSQL | `postgres:17-trixie` |
| Redis | `redis:7.4-bookworm` |

The upstream database tags may change over time. They are separate from the previously mirrored GHCR data-store image tags used by Helm.

### 5.4 Verify health and access the frontend

```bash
docker compose ps
curl -fsS http://localhost:8080/api/health
```

The expected state is seven healthy containers. Check the overall `status`, the individual service statuses, each backend's `db` and `redis` values, the notification `consumer` and the gateway's Redis status.

Open <http://localhost:8080>.

The administrator email is `admin@shop.local`. The generated password is stored in `.secrets/admin_password`; read it privately for sign-in. Do not include the password in committed files or shared logs. API integration tests passed previously. A separate manual browser sign-in was not recorded.

### 5.5 Run integration tests

```bash
docker compose --profile test run --rm --no-deps --build -T tests
```

The test container runs `scripts/test.sh` on the backend network. It can reach the gateway, Product Service, PostgreSQL and Redis without publishing internal service ports.

The API integration suite contains 21 tests. The recorded local runs passed 21/21. The CI build-and-test job also passed. Browser tests are optional and were not recorded as executed. Use development data only because the tests can modify application state.

### 5.6 Stop the stack

```bash
docker compose down
```

Named data volumes are retained. Do not use `down -v` unless their deletion is intended.

### 5.7 Legacy development mode

`scripts/run-local.sh` supports development without Docker. It requires the local PostgreSQL, Redis and Node.js toolchains and privately supplied `JWT_SECRET`, `INTERNAL_TOKEN` and `ADMIN_PASSWORD` values.

```bash
bash scripts/run-local.sh
bash scripts/run-local.sh --test
```

These are alternative invocation examples, not commands to run two simultaneous stacks. The legacy mode uses local PostgreSQL trust authentication and unauthenticated Redis. It is not the hardened deployment used for the Docker or Kubernetes acceptance criteria. Actual legacy-mode startup was not independently verified.

## 6. Private Container Registry

Registry namespace: `ghcr.io/abdosaad203`.

| Package | GitHub Actions access |
|---|---|
| `microshop-gateway` | Write |
| `microshop-user-service` | Write |
| `microshop-product-service` | Write |
| `microshop-order-service` | Write |
| `microshop-notification-service` | Write |
| `microshop-postgres` | Read |
| `microshop-redis` | Read |

The original seven private packages were published with tag `f70d601a98d4d147ddb67ad37e0f0911d502998a`. The five application images were built from source; the PostgreSQL and Redis images were mirrored from upstream.

To pull a private image, use a GitHub token with the required package read access:

```bash
docker login ghcr.io -u abdosaad203
docker pull ghcr.io/abdosaad203/microshop-gateway:f70d601a98d4d147ddb67ad37e0f0911d502998a
```

Enter the token privately at the password prompt. Docker authentication and a gateway pull were verified previously.

The workflow publishes the five application images with `GITHUB_SHA`. Successful publication was recorded in Run #33 at commit `2890451` and Run #36 at commit `488158a`. The short commit identifiers are not image tags; use the complete SHA when selecting a CI-published image. The Helm data-store tags remain unchanged.

For GitHub Actions, configure the repository's access under each package's **Manage Actions access** settings. The five application packages require Write access; the two existing database packages require Read access. Package access is separate from the permissions requested by the workflow's token. The first publication attempt failed with `permission_denied: write_package`; the retry succeeded after correcting package permissions.

The packages were configured as private. Recheck their current visibility and the published application tags before submission. Private packages may not be visible to reviewers without authorization; building the application from the public source with Docker Compose remains available.

SHA tags identify source revisions but do not guarantee registry-enforced tag immutability. The PostgreSQL package has recorded vulnerabilities (see Section 14).

## 7. Kubernetes Deployment

### 7.1 Prerequisites and scope

Docker, k3d or a compatible Kubernetes cluster, kubectl, Helm, OpenSSL and authorized GHCR access are required. The recorded configuration uses K3s `v1.35.12-k3s1` in a single-node k3d cluster with `local-path` storage.

The following instructions are for a fresh local environment. For an existing cluster or release, inspect its state first. Do not overwrite Secrets or delete PVCs to repeat the setup.

### 7.2 Create the local cluster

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

Skip cluster creation if `microshop` already exists.

### 7.3 Isolate the kubeconfig

```bash
mkdir -p "$HOME/.kube"
(umask 077; k3d kubeconfig get microshop > "$HOME/.kube/microshop-k3d.yaml")
chmod 600 "$HOME/.kube/microshop-k3d.yaml"

k() {
    kubectl --kubeconfig "$HOME/.kube/microshop-k3d.yaml" \
        --context k3d-microshop "$@"
}

h() {
    helm --kubeconfig "$HOME/.kube/microshop-k3d.yaml" \
        --kube-context k3d-microshop "$@"
}

k get nodes
k get storageclass
```

Use these functions in the same shell throughout the local deployment. Recreate them if opening another terminal. They explicitly select the local cluster rather than an unrelated staging or production context.

### 7.4 Create the namespace and application Secrets

```bash
./scripts/generate-secrets.sh
k create namespace microshop

k -n microshop create secret generic microshop-secrets \
    --from-file=postgres_password=.secrets/postgres_password \
    --from-file=redis_password=.secrets/redis_password \
    --from-file=jwt_secret=.secrets/jwt_secret \
    --from-file=internal_token=.secrets/internal_token \
    --from-file=admin_password=.secrets/admin_password
```

These creation commands are for a new namespace. The Helm chart references the existing Secret and does not embed credential values.

### 7.5 Configure registry authentication

Use a token with read access to the seven private packages. Do not reuse a write token unnecessarily.

```bash
(
    set -euo pipefail
    set +x
    umask 077
    config=$(mktemp)
    trap 'rm -f "$config"' EXIT

    read -r -s -p "GHCR read-only PAT: " token </dev/tty
    printf '\n'
    test -n "$token"

    auth=$(printf '%s:%s' 'abdosaad203' "$token" | base64 -w0)
    unset token
    printf '{"auths":{"ghcr.io":{"auth":"%s"}}}\n' "$auth" > "$config"
    unset auth

    k -n microshop create secret generic microshop-ghcr \
        --type=kubernetes.io/dockerconfigjson \
        --from-file=.dockerconfigjson="$config"
)

k -n microshop get secrets microshop-secrets microshop-ghcr
```

Expected Secret metadata: `Opaque` with five keys for `microshop-secrets`, and `kubernetes.io/dockerconfigjson` with one key for `microshop-ghcr`. Do not print or decode credential values. The chart references the registry Secret through `imagePullSecrets`.

### 7.6 Validate the Helm chart

```bash
h lint helm/microshop
h lint helm/microshop -f helm/microshop/values-scaled.yaml
h template microshop helm/microshop --namespace microshop
```

| Resource | Count |
|---|---:|
| Deployments | 7 |
| Services | 7 |
| NetworkPolicies | 9 |
| PersistentVolumeClaims | 2 |
| ConfigMaps | 1 |
| Total | 26 |

Helm lint, server-side validation and Kubeconform passed during local testing. Runtime readiness was subsequently verified in the CI/CD deployment.

### 7.7 Deploy PostgreSQL and Redis

The example uses the original published application tag. To deploy a newer application release, first confirm that its full SHA exists in all five application packages, then override `imageTag` with that SHA.

```bash
app_image_tag=f70d601a98d4d147ddb67ad37e0f0911d502998a

h upgrade --install microshop helm/microshop \
    --namespace microshop \
    --set-string imageTag="$app_image_tag" \
    --set appReplicas=0 \
    --wait --timeout 10m
```

This scales the application deployments to zero while the databases initialize. Do not run this on an existing serving release without accepting the resulting application downtime. Continue only after both PostgreSQL and Redis are ready.

### 7.8 Start and initialize application services

```bash
h upgrade microshop helm/microshop \
    --namespace microshop --reuse-values \
    --set appReplicas=1 --wait --timeout 10m
```

The first application startup uses one replica per service to reduce concurrent migration and product-seeding races. Scale only after initialization and readiness checks succeed.

### 7.9 Scale stateless services

```bash
h upgrade microshop helm/microshop \
    --namespace microshop --reuse-values \
    -f helm/microshop/values-scaled.yaml \
    --wait --timeout 10m
```

`values-scaled.yaml` sets `appReplicas: 2`.

| Deployment | Target replicas | Ready in Run #36 |
|---|---:|---:|
| Gateway | 2 | 2/2 |
| User Service | 2 | 2/2 |
| Product Service | 2 | 2/2 |
| Order Service | 2 | 2/2 |
| Notification Service | 2 | 2/2 |
| PostgreSQL | 1 | 1/1 |
| Redis | 1 | 1/1 |
| Total | 12 | 12/12 |

### 7.10 Verify resources and access the gateway

```bash
k -n microshop get deployments,pods,services,pvc,networkpolicies
k -n microshop port-forward --address 127.0.0.1 service/gateway 8080:8080
```

From a second terminal:

```bash
curl -fsS http://127.0.0.1:8080/api/health
```

Ensure that the Compose gateway or another process is not occupying port 8080 before forwarding. Inspect the individual health fields rather than relying only on the overall status or Helm's release status.

The full Kubernetes deployment, scaling and gateway health verification succeeded on the temporary GitHub-hosted k3d cluster in Run #36. The local VM deployment had separate startup difficulties; it was not shown to reach the same final state (see Section 14).

## 8. Kubernetes Configuration and Security

The chart defines resource requests and limits, TCP startup and liveness probes for application containers, HTTP readiness probes, database-specific readiness checks, non-root security contexts, read-only root filesystems, dropped capabilities, disabled privilege escalation, `RuntimeDefault` seccomp and disabled automatic service account token mounting.

### 8.1 Network policies

The namespace uses default-deny ingress and egress with explicit rules for the required traffic.

| Source | Permitted destination |
|---|---|
| Gateway | Four backend services and Redis |
| User Service | PostgreSQL and Redis |
| Product Service | PostgreSQL and Redis |
| Order Service | Product Service, PostgreSQL and Redis |
| Notification Service | PostgreSQL and Redis |
| Application services | Kubernetes DNS |

The NetworkPolicy controller was tested locally using temporary pods: the baseline connection was allowed, default-deny blocked it, and an explicit allow rule restored connectivity. The temporary test resources were removed. Run #36 confirmed nine deployed policies and healthy application communication under the configured rules. An exhaustive negative traffic test for every application-specific rule was not recorded.

### 8.2 Persistent storage

| Component | PVC | Requested capacity | Access mode | Storage class |
|---|---|---:|---|---|
| PostgreSQL | `postgres-data` | 1 GiB | ReadWriteOnce | `local-path` |
| Redis | `redis-data` | 512 MiB | ReadWriteOnce | `local-path` |

Both data-store deployments use `Recreate` and one replica. The PostgreSQL initialization SQL creates four databases. Redis uses authenticated access and append-only persistence. Both PVCs were Bound locally and in the successful deployment workflow.

Data retention across Kubernetes database pod recreation and node failure was not independently verified. Local-path storage and the Helm keep annotation are not backups or replicated storage.

## 9. Secrets Management

| Secret file | Purpose |
|---|---|
| `postgres_password` | Database authentication |
| `redis_password` | Redis authentication |
| `jwt_secret` | JWT signing |
| `internal_token` | Internal service authentication |
| `admin_password` | Administrator authentication |

`scripts/generate-secrets.sh` generates 32 random bytes per credential with OpenSSL, encoded as 64 hexadecimal characters, and stores them under `.secrets/`. Existing non-empty files are preserved.

Docker Compose mounts required secrets under `/run/secrets`. The entrypoint reads the files to provide runtime configuration. PostgreSQL reads its password from a file, and Redis generates its runtime configuration from the mounted password file.

Kubernetes uses service-specific Secret volume mounts. `microshop-secrets` stores application credentials, while `microshop-ghcr` stores registry authentication. The Helm templates reference existing Secrets. Kubernetes base64 encoding does not itself provide encryption at rest.

The generated values were checked against staged Git content before commits. Gitleaks reported zero detected leaks across eight commits at the recorded `2890451` checkpoint. Run #36 also passed the workflow's Git secret scan and image secret scans for the five application images. These are scanner results, not a guarantee that every historical Git object or image layer contains no credentials. The inherited history included demonstration credential literals; the identified values were replaced in the current configuration.

### Production recommendations (not implemented)

Use a secrets manager such as Vault with External Secrets Operator, Kubernetes encryption at rest, least-privilege RBAC, separate database users, credential rotation, short-lived registry credentials and audit logging. These are production recommendations, not features verified by this project.

## 10. CI/CD Pipeline

Workflow: `.github/workflows/ci-cd.yml`. The workflow uses GitHub-hosted `ubuntu-24.04` runners and supports push, pull request and manual dispatch events.

| Job | Responsibility |
|---|---|
| 01 - Security and Configuration Checks | Gitleaks, Hadolint, CodeQL, Helm and Kubeconform |
| 02 - Build, Test, Scan and Publish | Dependency scanning, Docker builds, integration tests, image vulnerability and secret scans, GHCR publication |
| 03 - Kubernetes Deployment | Manual deployment, initialization, scaling and health verification |
| 04 - Vulnerability Gate Test | Independent manual test using a previously identified vulnerable image |

```mermaid
flowchart TD
    Source[Push or Pull Request] --> Security[01: Security and Configuration Checks]
    Manual[Manual deploy mode] --> Security
    Security --> Build[02: Build and Integration Tests]
    Build --> Scan[Image Vulnerability and Secret Scans]
    Scan -->|Pass on main| Registry[Private GHCR]
    Scan -->|Fail| Block[Block Publication]
    Registry -->|Manual deploy mode| Kubernetes[03: Kubernetes Deployment]
    Kubernetes --> Health[Health Verification]
    Negative[Manual test-security-gate mode] --> Gate[04: Scan previously vulnerable image]
    Gate -->|Fixable vulnerabilities detected| ExpectedFailure[Expected workflow failure]
```

The main jobs are connected with `needs`. Job 02 does not run if Job 01 fails, and Job 03 requires a successful Job 02. The build, integration tests, image scans and publication share one runner job so the same built images are tested, scanned and pushed. A failed scan blocks publication. Publication is restricted to eligible events on `main`, not pull requests.

`GITHUB_TOKEN` is used for GHCR authentication. Test and temporary deployment application credentials are generated at runtime; no credential values are hardcoded in the workflow. Job 01 requests security-event permissions, Job 02 requests package-write permission, and the deploy and negative-test jobs request package-read permission.

### 10.1 Manual deployment

Open <https://github.com/abdosaad203/Electro-Pi-project/actions/workflows/ci-cd.yml>, select **Run workflow**, choose `main`, and select `deploy`.

After CI succeeds, the deployment job installs k3d and kubectl with checksum verification, creates a temporary cluster named `microshop-ci`, creates application and registry Secrets, deploys the databases, initializes the application at one replica per service, scales the application to two replicas per service and verifies the gateway health. The temporary cluster is deleted during workflow cleanup. This deployment is not a permanent production environment.

Run #34 initially failed because the k3d checksum file referenced `_dist/k3d-linux-amd64` while the downloaded binary had no `_dist/` prefix. The workflow was corrected to verify the downloaded file against its published hash without disabling checksum verification. Run #36 subsequently completed successfully.

### 10.2 Negative vulnerability-gate test

Select `test-security-gate` in the manual workflow menu on `main`. Job 04 authenticates to GHCR, pulls the previously scanned PostgreSQL image by digest, tags it locally as `microshop/postgres-gate-test:local` and runs `scripts/scan-images.sh`.

```text
ghcr.io/abdosaad203/microshop-postgres@sha256:bab97048e72a0b16e17189a01ea8a9f1b46b8299a42babc0fba699ddd2cf726a
```

Run #37 failed as expected on December 31, 2026. Authentication, image pulling and Trivy database retrieval succeeded. The scanner reported 29 HIGH and 1 CRITICAL fixable vulnerabilities and the script exited with code 1. The negative test therefore demonstrated gate enforcement rather than an infrastructure or scanner initialization error. This mode does not publish images or deploy Kubernetes.

## 11. Security Tooling

| Tool | Purpose | Configured policy |
|---|---|---|
| Gitleaks | Git history secret scanning | Findings block CI |
| Hadolint | Dockerfile linting | Errors block CI; warnings remain visible |
| CodeQL | Static application security analysis | Findings are submitted to GitHub Code Scanning |
| Trivy filesystem | Dependency vulnerability scanning | Report HIGH and CRITICAL findings |
| Trivy image | Application image vulnerability scanning | Fixable HIGH and CRITICAL findings block publication |
| Trivy secret | Application image secret scanning | Findings block publication |
| Kubeconform | Kubernetes manifest validation | Invalid resources block CI |
| Dependabot | Automated dependency updates | Weekly checks and proposed pull requests |

Actionlint was also used locally to validate the workflow and its embedded shell scripts.

### 11.1 Image vulnerability scanning

After building the application images, run:

```bash
./scripts/scan-images.sh \
    microshop/gateway:local \
    microshop/user-service:local \
    microshop/product-service:local \
    microshop/order-service:local \
    microshop/notification-service:local
```

The script uses Trivy `0.77.0` on temporary image archives with a reusable `microshop_trivy_cache` volume. It selects `HIGH,CRITICAL`, ignores findings without a known fix and returns a non-zero status if matching vulnerabilities or scanner errors occur. A finding exit code of 10 from Trivy is mapped to a failing script result. The CI job shares the Trivy database cache with dependency scanning.

### 11.2 Recorded security results

The five application images passed the configured gate locally and in the successful CI/CD runs. A local dependency scan examined six npm lockfiles and reported zero HIGH/CRITICAL findings using the cached vulnerability database; this is not a fresh database scan or proof of absence of other findings. The CI dependency scanner is report-only (`--exit-code 0`).

All six Dockerfiles passed the configured Hadolint error threshold. Five application Dockerfiles reported `DL3008` warnings for unpinned apt package versions. Kubeconform reported 26 valid resources, zero invalid resources, zero errors and zero skipped resources. CodeQL executed successfully in Job 01. Successful analysis does not mean that no security alerts exist.

### 11.3 Dependabot and alert review

`.github/dependabot.yml` schedules updates for npm, Docker, Docker Compose and GitHub Actions. Dependabot executed and generated update pull requests. The update branches were subsequently removed without merging the proposed dependency changes into `main`. Dependabot remains configured and may create new branches for future updates.

The GitHub Security and quality tab displayed a count of 20 in the recorded repository view. Their categories, severity distribution and individual remediation status were not established from that count. Review the open Dependabot and Code Scanning alerts before release or submission; do not treat a successful CI run as evidence that these alerts have been resolved.

## 12. Docker Compose vs. Kubernetes

| Feature | Docker Compose | Kubernetes |
|---|---|---|
| Deployment configuration | Compose YAML | Helm templates and values |
| Environment | Single Docker host | Kubernetes cluster |
| Service discovery | Docker network DNS | Kubernetes Services and DNS |
| Gateway access | Published localhost port | Local port-forward |
| Networking | Internal Docker networks | Default-deny and explicit allow NetworkPolicies |
| Scaling | Manual container scaling | Deployment replica management |
| Secrets | File-mounted Compose secrets | Kubernetes Secret volumes |
| Health | Container health checks | Startup, readiness and liveness probes |
| Storage | Named Docker volumes | PersistentVolumeClaims |
| Resource management | Container configuration | CPU and memory requests and limits |
| Updates | Container recreation | Deployment rollouts |
| Registry access | Docker login | `imagePullSecrets` |
| Operational complexity | Lower | Higher |

Compose provides a simpler development and integration-test environment. Kubernetes adds declarative orchestration and replica management. A single-node cluster with local storage does not provide node-level high availability.

## 13. Verification Results

The results below distinguish recorded execution from configuration checks. The successful remote deployment was tested at commit `488158a`; this documentation update does not represent a new application build.

### 13.1 Local Docker, registry and security checks

| Verification | Recorded result |
|---|---|
| Docker Compose | 7/7 containers healthy; gateway health `ok` during the verified runs |
| API integration tests | 21 passed, 0 failed in the recorded local runs |
| Private GHCR packages | Seven published under the original full SHA; configured private |
| Authenticated Docker pull | Successful gateway pull; PostgreSQL pull also verified in Run #37 |
| Gitleaks | Eight commits scanned, no detected leaks at checkpoint `2890451` |
| Hadolint | Six Dockerfiles passed configured error threshold |
| Trivy application images | Five passed the configured fixable HIGH/CRITICAL gate |
| Trivy dependency scan | Six lockfiles; zero HIGH/CRITICAL findings with cached database |
| Kubeconform | 26 valid, 0 invalid, 0 errors, 0 skipped |
| Helm and server-side validation | Passed; 26 accepted resources |
| Actionlint | Passed on the reorganized workflow before the checksum-path correction; the corrected workflow subsequently executed successfully |
| Local NetworkPolicy controller | Baseline allowed, default-deny blocked, explicit allow restored |

### 13.2 GitHub Actions evidence

| Run | Commit / mode | Observed result |
|---|---|---|
| [#33](https://github.com/abdosaad203/Electro-Pi-project/actions/runs/52865654906) | `2890451`, push, attempt 2 | Success in 2m 7s; security checks, build, tests, image scans and GHCR publication passed |
| [#36](https://github.com/abdosaad203/Electro-Pi-project/actions/runs/52869363580) | `488158a`, manual `deploy` | Success in 5m 18s; Jobs 01, 02 and 03 passed |
| [#37](https://github.com/abdosaad203/Electro-Pi-project/actions/workflows/ci-cd.yml) | Manual `test-security-gate` | Expected failure; Job 04 detected 30 fixable vulnerabilities and returned exit code 1 |

The Run #37 link points to the workflow list; select run number 37 for the detailed log. The successful run links provide access to the job logs for the recorded verification.

### 13.3 Kubernetes runtime results from Run #36

| Check | Observed result |
|---|---|
| Deployments | 7/7 available at the configured replica counts |
| Application replicas | Two per stateless service |
| PostgreSQL and Redis replicas | One each |
| Pods | 12/12 Running and Ready |
| Container restarts | 0 at the recorded check |
| Services | Seven ClusterIP services; no external IPs |
| PVCs | 2/2 Bound |
| NetworkPolicies | Nine present |
| Gateway port-forward | Successful after startup |
| Aggregate API health | `ok`; all individual status checks passed |

The first port-forward health request occurred before the local connection was ready. The second request succeeded and returned the following result:

```json
{
  "status": "ok",
  "services": {
    "products": { "db": "up", "redis": "up", "status": "up" },
    "users": { "db": "up", "redis": "up", "status": "up" },
    "orders": { "db": "up", "redis": "up", "status": "up" },
    "notifications": { "db": "up", "redis": "up", "consumer": "up", "status": "up" },
    "gateway": { "status": "up", "redis": "up" }
  }
}
```

### 13.4 Negative gate evidence from Run #37

```text
usr/local/bin/gosu (gobinary)
Total: 30 (HIGH: 29, CRITICAL: 1)
FAIL: microshop/postgres-gate-test:local has fixable vulnerabilities
Error: Process completed with exit code 1.
```

The negative test used a freshly downloaded Trivy vulnerability database. Its expected failure is evidence of the configured security gate, not a successful security scan of PostgreSQL.

## 14. Known Limitations

- **PostgreSQL:** Run #37 confirmed 29 HIGH and 1 CRITICAL fixable vulnerabilities in the mirrored PostgreSQL image's `gosu` binary/Go standard library, including `CVE-2025-68121`. This image remains in the development configuration. The mandatory publication gate applies to the five newly built application images, not the two previously mirrored data-store packages. A patched PostgreSQL image must be evaluated and rescanned before production use.
- **Local Kubernetes environment:** The local VM pulled the five private application images, provisioned both PVCs and eventually started PostgreSQL after importing data-store images with a local `IfNotPresent` override. Redis was still terminating at the last recorded local check. This does not invalidate the successful deployment on the separate GitHub-hosted cluster, but recovery of the local VM was not verified.
- **Persistence and availability:** Runtime scaling and PVC binding were demonstrated. Data retention across Kubernetes pod recreation, node failure and database failover were not independently tested. The data stores use single replicas and local-path storage. The deployment job removes its temporary cluster at completion.
- **Security alerts and credentials:** GitHub alerts require individual review. Pattern-based scanners and the recorded image scans do not establish that every historic credential literal or image layer is free of secrets. The original demonstration values remain a historical concern. Production credential rotation and database-user separation are not implemented.
- **Gateway and network verification:** The workflow checks the complete health response, including the gateway's Redis status, rather than relying only on the aggregate status. The local NetworkPolicy enforcement test passed; exhaustive negative connectivity checks between all application workloads were not recorded.
- **Application verification:** Browser tests and a separate manual administrator login demonstration were not recorded. The original API integration suite was executed successfully.
- **CI/CD environment:** An earlier runner-allocation delay and a package-write permission failure were encountered; the later normal CI and manual deployment runs succeeded. The CI deployment is temporary, not production. Earlier runner incident reference: <https://www.githubstatus.com/incidents/7tc25rmr251l>.

## 15. Repository and Submission

- Public source repository: <https://github.com/abdosaad203/Electro-Pi-project>
- Verified application/deployment revision: [488158a](https://github.com/abdosaad203/Electro-Pi-project/commit/488158a)
- Successful CI: <https://github.com/abdosaad203/Electro-Pi-project/actions/runs/52865654906>
- Successful CI/CD and Kubernetes deployment: <https://github.com/abdosaad203/Electro-Pi-project/actions/runs/52869363580>
- Negative vulnerability-gate test: Run #37 under <https://github.com/abdosaad203/Electro-Pi-project/actions/workflows/ci-cd.yml>
- Private package list (authorization required): <https://github.com/abdosaad203?tab=packages>
- Security alerts: <https://github.com/abdosaad203/Electro-Pi-project/security>

The workflow logs and recorded results in Section 13 provide execution evidence. Review the private package tags, open security alerts and final repository contents before submission. Do not include generated credentials, PATs, kubeconfig contents or registry authentication files.
