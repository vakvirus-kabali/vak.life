# VAK.life CI/CD Handbook

**Document type:** Engineering guide and operating handbook\
**Project:** VAK.life\
**Repository:** `vakvirus-kabali/vak.life`\
**Workflow:** `.github/workflows/ci.yml`\
**Primary branch:** `master`\
**Development branch:** `dev`\
**Development workstation:** Kabali\
**Production host:** Kala --- Dell PowerEdge T150, Ubuntu\
**Container registry:** GitHub Container Registry (GHCR)\
**Application framework:** Next.js\
**Last reviewed:** 21 December 2026

------------------------------------------------------------------------

## 1. Purpose and scope

This handbook explains how VAK.life moves from a code change on Kabali
to a verified deployment on Kala. It documents the current repository
workflow, the GitHub Actions pipeline, image publishing, the self-hosted
runner, Docker Compose deployment, health verification and operational
troubleshooting.

It is both:

-   A learning reference explaining the purpose of each part of the
    delivery pipeline.
-   An operating guide for understanding and investigating CI/CD runs.

This document describes the implementation inspected in
`.github/workflows/ci.yml` and the production/development Compose
configuration. It does not claim that future operational
capabilities---such as automated rollback, monitoring, alerting or
backups---already exist.

### 1.1 What CI/CD means

**Continuous Integration (CI)** automatically checks proposed or
committed code. The purpose is to identify problems early and
consistently, before changes are promoted.

**Continuous Delivery** keeps validated software ready for release. A
production release may still require a deliberate promotion or approval.

**Continuous Deployment (CD)** automates delivery to an environment
after the configured conditions are met. In VAK.life, pushes to `dev`
trigger development deployment, while pushes to `master` trigger
production deployment.

CI and CD are related but distinct: a successful CI run does not, by
itself, prove that deployment occurred.

### 1.2 Current milestone status

As of the last reviewed implementation and the project owner's
production verification:

  -----------------------------------------------------------------------
  Capability              Status                  Evidence /
                                                  qualification
  ----------------------- ----------------------- -----------------------
  CI workflow             Implemented and tested  GitHub Actions runs
                                                  lint, TypeScript,
                                                  Next.js build and
                                                  Docker build

  Development image       Implemented             Push to `dev` publishes
  publishing                                      GHCR image tags

  Development deployment  Implemented             Self-hosted runner
                                                  deploys the development
                                                  Compose service and
                                                  checks health

  Production image        Implemented             Push to `master`
  publishing                                      publishes an immutable
                                                  SHA-tagged image

  Production deployment   Deployed                Production workflow
                                                  succeeded; project
                                                  owner confirmed the new
                                                  image was running and
                                                  the site reflected the
                                                  changes

  Browser-level           Verified by project     The updated `vak.life`
  production verification owner                   was checked in a
                                                  browser

  Required production     Configuration not       A GitHub `production`
  reviewers               independently verified  environment reference
                                                  exists; actual required
                                                  reviewers must be
                                                  checked in repository
                                                  settings

  Automated rollback      Not implemented in the  Rollback procedure is a
                          reviewed workflow       production-hardening
                                                  work item

  Monitoring, alerting    Not established by this Track under Production
  and backups             workflow                Hardening & Operational
                                                  Readiness
  -----------------------------------------------------------------------

Statuses such as *implemented*, *tested*, *merged* and *deployed* are
not interchangeable. Reassess them when the workflow or infrastructure
changes.

------------------------------------------------------------------------

## 2. Infrastructure and responsibilities

VAK.life deliberately separates development, source control, domain
management and production hosting.

  -----------------------------------------------------------------------
  Component                           Responsibility
  ----------------------------------- -----------------------------------
  Kabali                              Local development, code changes and
                                      local verification

  GitHub repository                   Source of truth for source code,
                                      branches, pull requests and
                                      workflow definitions

  GitHub Actions                      Hosted CI jobs, image publishing
                                      and orchestration of deployment
                                      jobs

  GitHub Container Registry (GHCR)    Stores versioned Docker images

  Kala / Dell PowerEdge T150          Hosts the self-hosted runner and
                                      Docker workloads

  Self-hosted GitHub Actions runner   Executes deployment jobs on Kala

  Docker Engine                       Runs the application containers

  Docker Compose                      Defines and operates separate
                                      development and production
                                      application services

  NGINX                               Reverse proxy from the host to the
                                      application ports

  Cloudflare Tunnel / Cloudflare      Provides the configured external
                                      connectivity layer

  Hostinger                           Domain registration and domain
                                      management

  Next.js                             Application framework
  -----------------------------------------------------------------------

### 2.1 Environment separation

  ------------------------------------------------------------------------------------------------------------------
  Environment   Public hostname  Compose project   Compose file                             Host port Container port
  ------------- ---------------- ----------------- ----------------------------------- -------------- --------------
  Development   `dev.vak.life`   `vak-life-dev`    `/opt/vak-life-dev-compose.yaml`            `3001`         `3000`

  Production    `vak.life`       `vak-life-repo`   `/opt/vak-life-repo/compose.yaml`           `3000`         `3000`
  ------------------------------------------------------------------------------------------------------------------

Both host ports are configured to bind to `127.0.0.1`, keeping the
application ports local to Kala. NGINX proxies requests to the
corresponding local port. The application containers listen on port
`3000` internally.

The development and production Compose projects are independent. Do not
accidentally run a command against the wrong project or Compose file.

### 2.2 High-level delivery architecture

``` text
 KABALI — LOCAL DEVELOPMENT
          |
          | commit and push feature branch
          v
       GITHUB
          |
          | Pull request targeting dev
          v
    GITHUB ACTIONS — CI
    - npm ci
    - ESLint
    - TypeScript check
    - Next.js production build
    - Docker build verification
          |
          | merge feature branch into dev
          v
       DEV BRANCH
          |
          | push event
          v
    BUILD + PUBLISH DEV IMAGE
          |
          v
       GHCR
    :dev and :<commit-sha>
          |
          v
    SELF-HOSTED RUNNER ON KALA
          |
          v
    DEVELOPMENT COMPOSE
    project: vak-life-dev
    host port: 3001
          |
          v
    NGINX -> dev.vak.life


    DEVELOPMENT VALIDATION
          |
          | production approval / promotion
          | merge dev into master
          v
      MASTER BRANCH
          |
          v
    BUILD + PUBLISH PRODUCTION IMAGE
          |
          v
       GHCR
       :<commit-sha>
          |
          v
    GITHUB ENVIRONMENT: production
    (reviewer protection only if configured)
          |
          v
    SELF-HOSTED RUNNER ON KALA
          |
          v
    PRODUCTION COMPOSE
    project: vak-life-repo
    host port: 3000
          |
          v
    NGINX -> vak.life
```

The diagram represents the intended promotion process and the workflow's
branch-triggered behavior. A push to `master` is what triggers the
production publishing and deployment jobs. The GitHub environment can
pause the deployment for approval only when required reviewers or other
protection rules have actually been configured.

------------------------------------------------------------------------

## 3. Branching and release workflow

The agreed VAK.life engineering promotion flow is:

``` text
FEATURE BRANCH
      |
      v
Complete implementation
      |
      v
Test locally on Kabali
      |
      v
Merge feature branch into DEV
      |
      v
Deploy to Kala development environment
      |
      v
Validate the complete application
      |
      v
Production approval
      |
      v
Merge DEV into MASTER
      |
      v
Production deployment
```

### 3.1 Branch responsibilities

-   **Feature branch:** Isolated implementation work. Complete and
    locally test the feature here.
-   **`dev`:** Integration and development deployment branch. A push to
    this branch triggers the development image and deployment jobs.
-   **`master`:** Production release branch. A push to this branch
    triggers production image publishing and deployment.

Do not merge `master` into a feature branch as part of the normal
feature implementation flow. Production promotion happens only after the
feature has been integrated into `dev` and validated in the development
environment.

### 3.2 Pull requests

The workflow runs CI for pull requests targeting `dev` or `master`. The
deployment jobs are restricted to push events on their respective
branches; a pull request does not itself deploy the application.

Use pull requests to review and integrate changes. Before merging,
review the CI result and the actual change set. Do not create a
duplicate pull request if an appropriate one already exists.

### 3.3 Example Git commands

Run from the project repository on Kabali. Replace `<feature-branch>`
with the actual branch name.

``` bash
# Confirm the current branch and working tree
git branch --show-current
git status -sb

# Refresh remote branch information
git fetch origin

# Create and switch to a feature branch
git switch -c <feature-branch>

# Review changes before committing
git diff
git status

# Stage and commit the intended changes
git add <files>
git diff --cached
git commit -m "Describe the feature"

# Push the feature branch
git push -u origin <feature-branch>
```

After review and local verification, use the repository's pull-request
process to merge the feature branch into `dev`. Validate the deployed
development site before promoting `dev` to `master`.

------------------------------------------------------------------------

## 4. Continuous Integration (CI)

### 4.1 When CI runs

The workflow file is `.github/workflows/ci.yml`.

It is triggered by:

-   Pushes to `dev`.
-   Pushes to `master`.
-   Pull requests targeting `dev`.
-   Pull requests targeting `master`.

The `build-and-verify` job runs for all these events.

### 4.2 CI execution sequence

The current job runs on a GitHub-hosted `ubuntu-latest` runner and
performs the following steps:

  ---------------------------------------------------------------------------------
  Step                    Command / action                  Why it runs
  ----------------------- --------------------------------- -----------------------
  Checkout                `actions/checkout@v7`             Checks out the
                                                            repository revision
                                                            being validated

  Set up Node.js          `actions/setup-node@v7`, Node.js  Provides the expected
                          26, npm cache                     JavaScript runtime and
                                                            dependency cache

  Install dependencies    `npm ci`                          Installs the exact
                                                            dependency tree
                                                            described by the
                                                            lockfile

  Lint                    `npm run lint`                    Runs the repository's
                                                            ESLint checks

  TypeScript              `npx tsc --noEmit`                Checks TypeScript types
                                                            without emitting
                                                            compiled files

  Production build        `npm run build`                   Verifies that Next.js
                                                            can build the
                                                            application

  Docker build            `docker build -t vak-life:ci .`   Verifies that the
                                                            Docker image can be
                                                            built from the
                                                            repository
  ---------------------------------------------------------------------------------

The job has a 30-minute timeout.

### 4.3 Why each check matters

-   **`npm ci`:** Detects dependency/lockfile problems and provides a
    repeatable install.
-   **ESLint:** Finds code-quality and configured lint issues.
-   **TypeScript:** Detects type errors that may not be caught by
    linting.
-   **Next.js build:** Verifies that the production application build
    completes.
-   **Docker build:** Checks that the application can be packaged using
    the repository Dockerfile.

A green CI result means these configured checks passed for that workflow
run. It does not prove every user journey works, nor does it prove that
a deployment succeeded.

### 4.4 Permissions

The workflow defaults to:

``` yaml
permissions:
  contents: read
```

Jobs that publish images explicitly request `packages: write`.
Deployment jobs request package read access. This follows
least-privilege principles more closely than granting broad write
permissions to the entire workflow.

------------------------------------------------------------------------

## 5. Continuous Deployment (CD)

The pipeline has two deployment paths. They share the CI verification
job but publish and deploy different images to separate Compose
projects.

### 5.1 Development deployment

A push to `dev` follows this sequence:

1.  `build-and-verify` must succeed.
2.  `publish-image` builds and pushes the development image to GHCR.
3.  The image is tagged with both `dev` and the source commit SHA.
4.  `deploy-dev` runs on the self-hosted runner on Kala.
5.  The runner authenticates with GHCR and pulls the development image.
6.  Docker Compose recreates the `web` service in project
    `vak-life-dev`.
7.  The workflow polls the container health state.
8.  The job succeeds only when the container reports `healthy` within
    the configured retry window.

The deployment uses:

``` bash
docker compose -p vak-life-dev \
  -f /opt/vak-life-dev-compose.yaml pull web

docker compose -p vak-life-dev \
  -f /opt/vak-life-dev-compose.yaml \
  up -d --no-build --force-recreate web
```

The health verification checks the container for up to 30 attempts,
sleeping 5 seconds between attempts. This is a maximum polling window of
approximately 150 seconds, excluding command execution time.

### 5.2 Production deployment

A push to `master` follows this sequence:

1.  `build-and-verify` must succeed.
2.  `publish-production-image` builds and publishes the production image
    to GHCR.
3.  The production image is tagged with the full commit SHA.
4.  `deploy-production` references the GitHub environment named
    `production`.
5.  The self-hosted runner on Kala authenticates with GHCR and pulls the
    exact SHA-tagged image.
6.  Docker Compose recreates the production `web` service.
7.  The workflow polls the container health state.
8.  The job succeeds only when the container reports `healthy` within
    the retry window.

The production deployment uses the existing Compose project and file:

``` bash
docker compose -p vak-life-repo \
  -f /opt/vak-life-repo/compose.yaml pull web

docker compose -p vak-life-repo \
  -f /opt/vak-life-repo/compose.yaml \
  up -d --no-build --force-recreate web
```

The workflow passes `GHCR_IMAGE` and `IMAGE_TAG` as environment
variables so Compose selects the intended registry image and immutable
commit tag.

**Important:** The deployment does not build the application on Kala. It
pulls the image already built and published by GitHub Actions. The
`--no-build` option prevents Compose from building a local image during
deployment.

### 5.3 Why development and production tags differ

  -------------------------------------------------------------------------
  Tag                     Purpose                 Behavior
  ----------------------- ----------------------- -------------------------
  `dev`                   Convenient reference to Mutable tag; it can point
                          the latest development  to a newer image after
                          image                   another development push

  `<full-commit-sha>`     Identifies the image    Immutable-by-convention
                          built from a specific   release reference; use it
                          commit                  to identify the exact
                                                  image version
  -------------------------------------------------------------------------

Production deploys by commit SHA rather than a moving `latest` tag. This
makes it possible to identify precisely which source revision produced
the running image and provides a foundation for a future rollback
procedure.

A SHA tag identifies an image; it does not automatically implement
rollback.

------------------------------------------------------------------------

## 6. GitHub Container Registry (GHCR)

GHCR stores the Docker images produced by the pipeline.

Repository image:

``` text
ghcr.io/vakvirus-kabali/vak.life
```

The development publishing job pushes:

``` text
ghcr.io/vakvirus-kabali/vak.life:dev
ghcr.io/vakvirus-kabali/vak.life:<commit-sha>
```

The production publishing job pushes:

``` text
ghcr.io/vakvirus-kabali/vak.life:<commit-sha>
```

### 6.1 Authentication

GitHub Actions uses the workflow's `GITHUB_TOKEN` through the Docker
login action. The publishing job has package write permission. The
deployment job uses package read permission to pull the image.

Do not put a personal access token or registry password in the workflow
file, Compose file or repository. Do not print tokens in logs or share
them in screenshots.

### 6.2 Build once, deploy the published image

The intended artifact flow is:

``` text
Source commit
     |
     v
GitHub Actions build
     |
     v
GHCR image tagged with commit SHA
     |
     +------> Kala development or production deployment
```

The same commit-specific image artifact can be identified consistently
across the pipeline. Production deployment should not silently rebuild
different source on the server.

------------------------------------------------------------------------

## 7. Self-hosted runner on Kala

### 7.1 What the runner does

A GitHub-hosted runner executes the CI checks and image publishing jobs.
A self-hosted runner installed on Kala executes the deployment jobs that
need access to the Docker Engine and local Compose files on the
production host.

The registered runner is named `kaala` and uses the default labels:

-   `self-hosted`
-   `Linux`
-   `X64`

The workflow selects it with:

``` yaml
runs-on: self-hosted
```

The runner service was installed and started under the `vakadmin`
account. That account has Docker access.

### 7.2 Operational checks

Run these commands on Kala from the runner installation directory:

``` bash
cd /opt/actions-runner

# Check the runner service
sudo ./svc.sh status

# Check Docker access for the runner account
sudo -u vakadmin docker ps
```

The runner must be online and able to use Docker for deployment jobs to
execute successfully.

### 7.3 Security considerations

A self-hosted runner has access to the machine and resources available
to its operating-system account. Protect it accordingly:

-   Do not run untrusted pull-request code on a privileged production
    runner.
-   Keep the runner service and host operating system updated.
-   Restrict who can modify workflows that execute on the runner.
-   Do not expose runner registration tokens or credentials.
-   Keep Docker access limited to trusted administrators and workflows.
-   Review runner logs and service status when jobs remain queued or
    fail to start.

The deployment jobs in the current workflow run only for push events on
`dev` or `master`; the pull-request event does not satisfy those
deployment job conditions.

------------------------------------------------------------------------

## 8. Docker Compose deployment configuration

### 8.1 Production Compose project

Production uses:

``` text
Working directory: /opt/vak-life-repo
Compose project:   vak-life-repo
Compose file:      /opt/vak-life-repo/compose.yaml
Application port:  container 3000
Host bind:         127.0.0.1:3000
```

The Compose file selects the image using:

``` yaml
image: ${GHCR_IMAGE:-vak-life}:${IMAGE_TAG:-local}
```

It reads runtime variables from the configured environment file:

``` yaml
env_file:
  - ${APP_RUNTIME_ENV_FILE:-.env}
```

The deployment workflow overrides the image name and tag but does not
replace or rewrite the production runtime `.env` file.

### 8.2 Development Compose project

Development uses:

``` text
Compose project: vak-life-dev
Compose file:    /opt/vak-life-dev-compose.yaml
Host bind:       127.0.0.1:3001
Container port:  3000
```

The development runtime environment file is maintained separately from
production.

### 8.3 Do not mix environments

Before running a manual Compose command, explicitly identify the target
project and file. Avoid running a bare `docker compose up` from an
unexpected working directory.

For production inspection:

``` bash
docker compose -p vak-life-repo \
  -f /opt/vak-life-repo/compose.yaml ps

docker compose -p vak-life-repo \
  -f /opt/vak-life-repo/compose.yaml logs --tail=100 web
```

For development inspection:

``` bash
docker compose -p vak-life-dev \
  -f /opt/vak-life-dev-compose.yaml ps

docker compose -p vak-life-dev \
  -f /opt/vak-life-dev-compose.yaml logs --tail=100 web
```

These are inspection commands. Do not use `down -v` as a routine
troubleshooting command; it can delete named volumes and persistent
data.

------------------------------------------------------------------------

## 9. Deployment health checks

The Compose service defines an HTTP health check against the application
on port `3000` inside the container. The GitHub Actions deployment job
also inspects the container health state after recreation.

The workflow:

-   Finds the Compose `web` container ID.
-   Fails if no container ID is returned.
-   Checks the container's health status repeatedly.
-   Succeeds when the status is `healthy`.
-   Prints container logs and fails if the status becomes `unhealthy`.
-   Prints logs and fails if the health polling window expires.

### 9.1 What a healthy result proves

A healthy result confirms that the configured container health check
passed. It is useful evidence that the application process is responding
to the configured HTTP request.

It does not by itself prove:

-   Every page renders correctly.
-   Authentication or other user journeys work.
-   External integrations are healthy.
-   NGINX and Cloudflare are correctly routing every request.
-   The application is performing acceptably under load.

After a production deployment, also check the public website in a
browser and exercise the changed functionality.

### 9.2 Manual verification commands

On Kala:

``` bash
# Container status
docker compose -p vak-life-repo \
  -f /opt/vak-life-repo/compose.yaml ps

# Recent application logs
docker compose -p vak-life-repo \
  -f /opt/vak-life-repo/compose.yaml logs --tail=100 web

# Local application response
curl -I http://127.0.0.1:3000

# NGINX configuration syntax
sudo nginx -t

# NGINX service status
sudo systemctl status nginx --no-pager
```

For production, also visit `https://vak.life`. For development, visit
`https://dev.vak.life`.

------------------------------------------------------------------------

## 10. GitHub production environment protection

The production deployment job references:

``` yaml
environment:
  name: production
```

This associates the deployment with a GitHub environment named
`production`.

**Referencing an environment does not automatically mean a human
approval is required.** Required reviewers and other protection rules
must be configured in the repository's GitHub environment settings.

### 10.1 Required configuration review

In the repository:

1.  Open **Settings**.
2.  Open **Environments**.
3.  Select **production**.
4.  Review **Required reviewers** and any other configured deployment
    protection rules.
5.  Confirm the intended authorized reviewer(s).
6.  Save the configuration and verify it is active.

Do not describe production approval as enforced until this configuration
has been checked.

### 10.2 Workflow concurrency

The current workflow defines concurrency by workflow name and Git
reference and sets:

``` yaml
cancel-in-progress: true
```

This prevents older runs on the same reference from continuing when a
newer run starts. It can also cancel an in-progress run. Because
production deployment is an operationally sensitive action, review this
behavior during Production Hardening. A safer deployment-specific
concurrency policy should avoid interrupting a deployment halfway
through its steps while still preventing overlapping releases.

------------------------------------------------------------------------

## 11. Troubleshooting guide

Start with the failing job and step in the GitHub Actions run. Identify
whether the failure occurred in CI, image publishing, runner execution,
Compose deployment or health verification before changing the server.

  ----------------------------------------------------------------------------
  Symptom                 Likely area                  First checks
  ----------------------- ---------------------------- -----------------------
  Workflow does not start Trigger or branch            Confirm the event is a
                                                       push to `dev`/`master`
                                                       or a PR targeting one
                                                       of them

  CI fails at `npm ci`    Dependencies                 Check
                                                       `package-lock.json` and
                                                       package manifest
                                                       consistency

  Lint or TypeScript      Source code                  Read the exact
  fails                                                diagnostic and fix the
                                                       source before promotion

  Next.js build fails     Application build            Reproduce with `npm ci`
                                                       and `npm run build`
                                                       locally

  Docker build fails      Dockerfile/build context     Review Dockerfile,
                                                       `.dockerignore` and
                                                       build logs

  GHCR push fails         Registry                     Check the publishing
                          permissions/authentication   job's `packages: write`
                                                       permission and login
                                                       step

  Deployment job remains  Self-hosted runner           Check that the `kaala`
  queued                                               runner is online and
                                                       its service is active

  GHCR pull fails on Kala Registry access              Inspect login and pull
                                                       errors; confirm package
                                                       visibility and read
                                                       access

  Compose cannot find its Server path/configuration    Confirm the exact
  file                                                 Compose file path in
                                                       the workflow exists

  Container exits         Application/runtime          Inspect
                                                       `docker compose logs`
                                                       and container state

  Health check times out  App readiness/health         Inspect container logs
                          endpoint                     and the configured
                                                       health check

  Local app responds but  Proxy/DNS/tunnel path        Check NGINX, Cloudflare
  public site fails                                    Tunnel and DNS
                                                       configuration
                                                       separately
  ----------------------------------------------------------------------------

### 11.1 Useful diagnostic commands

``` bash
# Runner
cd /opt/actions-runner
sudo ./svc.sh status

# Docker daemon
sudo systemctl status docker --no-pager

# All containers
docker ps -a

# Production service
docker compose -p vak-life-repo \
  -f /opt/vak-life-repo/compose.yaml ps

# Production logs
docker compose -p vak-life-repo \
  -f /opt/vak-life-repo/compose.yaml logs --tail=200 web

# Development service
docker compose -p vak-life-dev \
  -f /opt/vak-life-dev-compose.yaml ps

# Development logs
docker compose -p vak-life-dev \
  -f /opt/vak-life-dev-compose.yaml logs --tail=200 web

# NGINX
sudo nginx -t
sudo systemctl status nginx --no-pager

# Disk capacity
df -h
```

Do not respond to a failed deployment by deleting containers, images,
volumes or environment files indiscriminately. Capture the failing job
output and relevant logs first. Preserve the current production
configuration while diagnosing.

------------------------------------------------------------------------

## 12. Release verification checklist

### 12.1 Before merging a feature into `dev`

-   [ ] Feature implementation is complete.
-   [ ] Local verification on Kabali has passed.
-   [ ] The intended files are the only files included in the change.
-   [ ] The pull request targets `dev`.
-   [ ] Required CI checks have passed.
-   [ ] Review comments and conflicts have been addressed.

### 12.2 After deployment to development

-   [ ] Development publish job succeeded.
-   [ ] Development deployment job succeeded.
-   [ ] The development container is healthy.
-   [ ] `https://dev.vak.life` loads.
-   [ ] Changed functionality has been tested in the browser.
-   [ ] No unexpected application errors appear in logs.

### 12.3 Before production promotion

-   [ ] Development validation is complete.
-   [ ] Production change is approved.
-   [ ] The intended `dev` changes are promoted to `master` using the
    agreed PR process.
-   [ ] CI passes for the production promotion.
-   [ ] GitHub `production` environment protection has been verified.
-   [ ] The production image is identifiable by commit SHA.

### 12.4 After production deployment

-   [ ] Production image publishing succeeded.
-   [ ] Production deployment job succeeded.
-   [ ] Production container is healthy.
-   [ ] `https://vak.life` loads.
-   [ ] Changed functionality has been checked in a browser.
-   [ ] Application logs show no new critical errors.
-   [ ] The deployed commit SHA is recorded.

A checked item should represent a verification that was actually
performed, not an assumption based on another job's success.

------------------------------------------------------------------------

## 13. Security and operational boundaries

-   Keep `.env` files and credentials out of Git.
-   Use GitHub-managed tokens and narrowly scoped job permissions.
-   Do not expose runner registration tokens, registry credentials or
    personal access tokens.
-   Keep development and production runtime configuration separate.
-   Keep the application ports bound to loopback unless the network
    architecture is deliberately changed.
-   Restrict access to the self-hosted runner and Docker daemon.
-   Review workflow changes carefully because deployment workflows
    execute commands on the production host.
-   Keep production Compose paths and runtime environment files stable
    unless a reviewed infrastructure change requires otherwise.
-   Do not treat a successful deployment as proof that backups,
    monitoring, rollback or disaster recovery exist.

------------------------------------------------------------------------

## 14. Known limitations and next hardening work

The CI/CD pipeline is implemented and has successfully deployed the
application. The following operational improvements are separate work
items for **Phase 12 --- Production Hardening & Operational Readiness**.

  ----------------------------------------------------------------------------
  Work item               Current position             Intended outcome
  ----------------------- ---------------------------- -----------------------
  Verify required         Not independently verified   Confirm production
  production reviewers                                 release approval is
                                                       enforced if required

  Deployment concurrency  Current workflow uses        Prevent overlapping or
  safety                  `cancel-in-progress: true`   interrupted production
                                                       deployments

  Rollback procedure      Not implemented in the       Document and test a
                          reviewed workflow            safe return to a
                                                       previously deployed SHA
                                                       image

  Monitoring and alerting Not established by this      Detect
                          workflow                     application/server
                                                       availability and
                                                       resource issues

  Centralised logging     Not established by this      Make application and
                          workflow                     infrastructure
                                                       diagnostics easier

  Backups and disaster    Not established by this      Define backup scope,
  recovery                workflow                     retention and restore
                                                       testing

  Server security         Separate workstream          Review host, Docker,
  hardening                                            runner, SSH and network
                                                       security

  Operational             This handbook                Maintain accurate
  documentation                                        procedures as the
                                                       pipeline evolves
  ----------------------------------------------------------------------------

### 14.1 Rollback design principle

Production images are tagged by commit SHA, which provides a useful
basis for rollback. A rollback process must still be designed and
tested. It should identify the last known-good SHA, verify that its
image remains available, redeploy it using the existing production
Compose project and file, and confirm health and browser behavior.

Do not improvise rollback commands during an incident or change the
production `.env` file as part of an image rollback unless a separately
reviewed change requires it.

------------------------------------------------------------------------

## 15. Reusable engineering assets

The VAK Engineering principle is:

**Build Once, Document Once, Automate Once, Reuse Everywhere.**

  -----------------------------------------------------------------------
  Asset                   Classification          Reuse approach
  ----------------------- ----------------------- -----------------------
  CI checks for Next.js   Adaptable               Adjust Node.js version
                                                  and project scripts

  GitHub Actions CI/CD    Adaptable               Parameterize branch
  workflow structure                              names, image name and
                                                  deployment target

  GHCR image publishing   Adaptable               Replace
  pattern                                         repository/package
                                                  identifiers

  SHA-based release image Reusable pattern        Preserve immutable
  tagging                                         release identification

  Self-hosted runner      Adaptable               Configure a trusted
  deployment pattern                              runner and secure host
                                                  access

  Separate Compose        Reusable pattern        Set project names,
  projects per                                    paths, ports and
  environment                                     environment files

  Container health        Adaptable               Match the health check
  verification                                    to the application's
                                                  real readiness endpoint

  Release checklist       Reusable                Add
                                                  application-specific
                                                  verification steps

  VAK.life domains and    Project-specific        Do not copy into
  server paths                                    generic templates
  -----------------------------------------------------------------------

Promote assets into the separate VAK Engineering Boilerplate repository
only after they have been validated and separated from VAK.life-specific
values.

------------------------------------------------------------------------

## 16. Document maintenance

Update this handbook whenever any of the following changes:

-   Branch names or promotion strategy.
-   Workflow triggers, jobs, permissions or actions.
-   Node.js version or CI verification commands.
-   GHCR package name or image tagging strategy.
-   Self-hosted runner name, location or service configuration.
-   Development or production Compose paths, project names, ports or
    environment files.
-   NGINX upstreams or public hostnames.
-   Deployment health checks or rollback behavior.

For each meaningful update, record the date, the change, the
verification performed and any remaining limitation.

### Related project documentation

-   [VAK.life Engineering Handbook](VAK-life-Engineering-Handbook.md)
-   [DevOps notes](dev-ops.md)
-   [Cloudflare and NGINX architecture
    handbook](cloudflare-nginx-handbook-with-architecture.md)
-   [Ubuntu server setup and
    troubleshooting](ubuntu-server-setup-and-troubleshooting.md)

### Source of truth

The repository implementation is authoritative. Before changing this
handbook, inspect the current versions of:

-   `.github/workflows/ci.yml`
-   `compose.yaml`
-   `/opt/vak-life-dev-compose.yaml` on Kala
-   The production and development runtime environment configuration
    (without exposing secret values)

Do not copy credentials or secret environment values into this document.
