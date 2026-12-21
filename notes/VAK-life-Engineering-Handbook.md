# VAK.life Engineering Handbook

## Local development, Dockerization and engineering foundation

**Project:** VAK.life\
**Repository:** `vakvirus-kabali/vak.life`\
**Framework:** Next.js\
**Development workstation:** Kabali\
**Production host:** Kala --- Dell PowerEdge T150 (Ubuntu)\
**Domain management:** Hostinger\
**Source control and CI/CD:** GitHub and GitHub Actions

------------------------------------------------------------------------

## 1. Infrastructure overview

  -----------------------------------------------------------------------
  Component                           Responsibility
  ----------------------------------- -----------------------------------
  Kabali                              Local development and verification

  GitHub                              Source control, branches, pull
                                      requests and workflow definitions

  GitHub Actions                      Continuous Integration and
                                      deployment orchestration

  GHCR                                Docker image storage

  Kala --- Dell PowerEdge T150        Development and production Docker
                                      hosting

  Self-hosted GitHub Actions runner   Executes deployment jobs on Kala

  Docker / Docker Compose             Application container runtime and
                                      service management

  NGINX                               Reverse proxy to the application
                                      containers

  Cloudflare                          External connectivity layer

  Hostinger                           Domain management

  Next.js                             Web application framework
  -----------------------------------------------------------------------

VAK.life now has an operational CI/CD pipeline. GitHub Actions validates
code, publishes Docker images to GHCR and deploys to the appropriate
Compose environment on Kala.

The production deployment was verified by a successful GitHub Actions
run and the project owner's browser check of `https://vak.life`.

## 2. Engineering workflow

The agreed promotion flow is:

``` text
Feature branch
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
Validate the application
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

Do not merge `master` into a feature branch as part of normal feature
development. Production promotion happens after development deployment
and validation.

## 3. Local environment checks

Run in PowerShell:

``` powershell
wsl --status
wsl --version
docker --version
docker compose version
docker info
node -v
npm -v
git --version
```

Move to the project directory:

``` powershell
cd D:\APPs\vak.life
Get-Location
```

## 4. Git preflight and change review

``` powershell
git remote -v
git branch --show-current
git status -sb
git fetch origin
git log -5 --oneline --decorate
```

Review before committing:

``` powershell
git diff
git add <file-or-folder>
git diff --cached
git commit -m "Describe the change"
git push -u origin <feature-branch>
```

Use pull requests for branch promotion and review. Check CI results
before merging.

## 5. `package.json` scripts

Keep this reference synchronized with the actual `package.json` scripts
whenever they change.

  -----------------------------------------------------------------------
  Script                              Purpose
  ----------------------------------- -----------------------------------
  `dev-server`                        Starts the Next.js development
                                      server

  `build`                             Builds the Next.js application for
                                      production

  `start`                             Starts the standard Next.js
                                      production server

  `lint`                              Runs ESLint

  `docker:build`                      Builds Compose services

  `docker:config`                     Validates resolved Compose
                                      configuration

  `docker:up`                         Builds and starts Compose services

  `docker:down`                       Stops and removes Compose
                                      containers and default network

  `docker:ps`                         Displays Compose service status

  `docker:logs`                       Follows Compose service logs

  `branch:protect`                    Previews branch-protection changes

  `branch:protect-apply`              Applies and verifies
                                      branch-protection settings
  -----------------------------------------------------------------------

Example:

``` powershell
npm run lint
npm run build
npm run docker:config
npm run docker:build
npm run docker:up
npm run docker:ps
npm run docker:logs
```

The production container runs the Next.js standalone `server.js`; it
does not use the standard `npm run start` script.

## 6. Dockerization foundation

The project uses a multi-stage Dockerfile:

1.  `deps` installs dependencies using `npm ci`.
2.  `builder` builds the Next.js application.
3.  `runner` contains the standalone runtime and runs as a non-root
    user.

Next.js standalone output is enabled in `next.config.ts`. The
`.dockerignore` excludes local dependencies, build output, Git metadata
and real environment files from the Docker build context.

Build and inspect locally:

``` powershell
docker build -t vak-life:local .
docker images
docker image inspect vak-life:local
```

Use Docker Compose for normal service operation:

``` powershell
docker compose config
docker compose up -d --build
docker compose ps
docker compose logs -f web
docker compose down
```

Do not use `docker compose down -v` as a routine troubleshooting
command; it can remove persistent volumes.

## 7. Environment variables and secrets

The repository contains `.env.example` for non-secret configuration.
Real environment files must remain untracked.

``` powershell
git check-ignore -v .env .env.example
git ls-files -- .env
```

Never commit credentials, registry tokens, runner tokens or real
production environment values. Keep development and production runtime
configuration separate.

## 8. CI/CD

The authoritative workflow is `.github/workflows/ci.yml`.

At a high level:

-   Pull requests targeting `dev` or `master` run CI verification.
-   Pushes to `dev` run CI, publish a development image to GHCR and
    deploy the development Compose project on Kala.
-   Pushes to `master` run CI, publish a commit-SHA-tagged production
    image and deploy the production Compose project on Kala.
-   Deployment jobs use the self-hosted runner.
-   Deployment jobs verify container health after recreating the
    service.

The dedicated guide explains the workflow, image tags, runner,
environment separation, troubleshooting and operational checks:

**[VAK.life CI/CD Handbook](VAK-life-CI-CD-Handbook.md)**

## 9. Deployment environments

  ------------------------------------------------------------------------------------------------------
  Environment   Compose project   Compose file                                Host port Public hostname
  ------------- ----------------- ----------------------------------- ----------------- ----------------
  Development   `vak-life-dev`    `/opt/vak-life-dev-compose.yaml`               `3001` `dev.vak.life`

  Production    `vak-life-repo`   `/opt/vak-life-repo/compose.yaml`              `3000` `vak.life`
  ------------------------------------------------------------------------------------------------------

The application ports bind to loopback on Kala. NGINX proxies public
requests to the appropriate local port. Preserve the existing Compose
project names, file paths, port mappings and runtime environment files
unless a reviewed infrastructure change requires otherwise.

## 10. Production status and next work

The CI/CD pipeline has been implemented, tested and used for production
deployment. The project owner confirmed that the updated production
application was visible in the browser.

The next major phase is **Phase 12 --- Production Hardening &
Operational Readiness**. Its work includes deployment safety and
rollback, monitoring and alerting, centralised logging, backup and
disaster recovery, server security hardening and operational
documentation.

Do not classify those future capabilities as complete until they have
been implemented and verified.

## 11. Reusability register

  Asset                                                   Classification
  ------------------------------------------------------- ------------------
  Git and environment preflight commands                  Reusable
  `.dockerignore` and environment-file handling pattern   Reusable
  Next.js multi-stage Dockerfile                          Adaptable
  Docker Compose environment pattern                      Adaptable
  GitHub Actions CI/CD workflow                           Adaptable
  GHCR SHA-based image tagging                            Reusable pattern
  Self-hosted runner deployment pattern                   Adaptable
  VAK.life content, domains and server paths              Project-specific

The engineering principle is: **Build Once, Document Once, Automate
Once, Reuse Everywhere.**

------------------------------------------------------------------------

## Related documentation

-   [CI/CD Handbook](VAK-life-CI-CD-Handbook.md)
-   [DevOps notes](dev-ops.md)
-   [Cloudflare and NGINX architecture
    handbook](cloudflare-nginx-handbook-with-architecture.md)
-   [Ubuntu server setup and
    troubleshooting](ubuntu-server-setup-and-troubleshooting.md)
