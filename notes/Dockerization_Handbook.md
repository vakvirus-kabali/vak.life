# Reusable Dockerization Handbook

## VAK Engineering Foundation

**Version:** 1.0\
**Status:** Initial reusable procedure, validated against the VAK.life
local Dockerization\
**Reference implementation:** VAK.life (Next.js, Node.js 26, Docker
Desktop on Windows/WSL)

------------------------------------------------------------------------

## 1. Purpose

This handbook documents a repeatable way to package a web application
into a Docker image for local testing and later deployment.

Use it as a starting point for future projects. Treat commands and
configuration as a template: inspect each project's framework, package
manager, build process, runtime requirements, and security needs before
copying them.

### Outcomes

-   A reproducible production build.
-   A small, multi-stage Docker image.
-   A non-root runtime user.
-   A locally running container that can be tested before deployment.
-   Documented checks that can later be automated in CI/CD.

------------------------------------------------------------------------

## 2. Reference environment

The VAK.life exercise used:

  Area                  VAK.life reference
  --------------------- ---------------------------------------------
  Development machine   Kabali, Windows with WSL and Docker Desktop
  Project directory     `D:\APPs\vak.life`
  Framework             Next.js
  Runtime               Node.js 26
  Base image            `node:26-trixie-slim`
  Package manager       npm
  Lockfile              `package-lock.json`
  Local image tag       `vak-life:local`
  Container port        `3000`
  Runtime user          `nextjs` (UID 1001)

For another project, replace these values with that project's actual
configuration.

------------------------------------------------------------------------

## 3. Prerequisites

Install and verify:

-   Git
-   Docker Desktop
-   WSL 2 on Windows
-   The project's supported runtime and package manager
-   A working application build
-   A committed dependency lockfile

Check Docker is available:

``` powershell
docker --version
docker info
```

Check the project files:

``` powershell
Get-ChildItem
```

For an npm-based Node project, confirm that `package.json` and
`package-lock.json` are present.

**Rule:** Do not create a Dockerfile until you understand how the
project installs dependencies, builds, and starts in production.

------------------------------------------------------------------------

## 4. Prepare the application for a standalone production build

For Next.js, configure standalone output in `next.config.ts` (or the
project's actual Next config file).

Preserve existing project settings and add `output: "standalone"`:

``` typescript
import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  output: "standalone",

  // Keep the project's existing configuration below.
};

export default nextConfig;
```

The snippet above illustrates the setting only. Do not replace an
existing configuration file wholesale; retain options already required
by the application.

A successful Next.js build should produce `.next/standalone`.

------------------------------------------------------------------------

## 5. Create `.dockerignore`

Create `.dockerignore` at the repository root:

``` dockerignore
node_modules
.next
.git
.github
Dockerfile
docker-compose.yml
compose.yaml
.env*
!.env.example
npm-debug.log*
README.md
```

Review this list for your project. Do not exclude files needed by the
build. Keep real secrets out of the build context and source control.
The example allows `.env.example` but excludes actual `.env*` files.

------------------------------------------------------------------------

## 6. Create a multi-stage Dockerfile

The VAK.life reference uses three stages:

1.  `deps` --- installs locked dependencies.
2.  `builder` --- builds the application.
3.  `runner` --- contains only the production runtime output.

Reference Dockerfile:

``` dockerfile
# Stage 1: Install dependencies
FROM node:26-trixie-slim AS deps
WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci

# Stage 2: Build application
FROM node:26-trixie-slim AS builder
WORKDIR /app

COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

# Stage 3: Production runtime
FROM node:26-trixie-slim AS runner
WORKDIR /app

# Apply available OS package security updates at build time.
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get upgrade -y \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

ENV NODE_ENV=production
ENV PORT=3000
ENV HOSTNAME="0.0.0.0"

RUN groupadd --system --gid 1001 nodejs \
    && useradd --system --uid 1001 --gid nodejs nextjs

COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static
COPY --from=builder --chown=nextjs:nodejs /app/public ./public

USER nextjs

EXPOSE 3000

CMD ["node", "server.js"]
```

### Important adaptation notes

-   Pin a supported Node LTS major and a suitable official image variant
    for the project. Recheck the supported Node release line before
    starting a new project.
-   Keep the same compatible Node major and OS family across stages
    unless you have a reason not to.
-   `npm ci` requires a lockfile and installs the locked dependency
    tree.
-   The `npm run build` command must exist in `package.json`.
-   The standalone output path and static/public assets must match the
    framework configuration.
-   The `apt-get upgrade` step updates packages available in the
    selected Debian repositories at build time. It does **not**
    guarantee a vulnerability-free image.
-   Do not blindly purge packages such as Perl. First establish whether
    the application, OS tools, or runtime depends on them.
-   The runtime user is non-root. Keep this property and verify it in
    the resulting image.
-   If the project needs native modules or additional runtime files,
    include and test them explicitly.

------------------------------------------------------------------------

## 7. Build the image

Run commands from the repository root, where the Dockerfile is located:

``` powershell
docker build -t <project-name>:local .
```

VAK.life command:

``` powershell
docker build -t vak-life:local .
```

A successful build ends with the image being exported and tagged. If it
fails, fix the first actual build error before moving on.

Useful checks:

``` powershell
docker image ls
docker image inspect vak-life:local
```

------------------------------------------------------------------------

## 8. Run the container locally

Start the container:

``` powershell
docker run -d --name vak-life -p 3000:3000 vak-life:local
```

Open:

``` text
http://localhost:3000
```

Replace the name, host port, container port, and image tag for other
projects.

Check status and logs:

``` powershell
docker ps
docker logs vak-life
```

Check the HTTP response:

``` powershell
Invoke-WebRequest http://localhost:3000
```

If the application is unavailable, inspect logs and container status
before changing the Dockerfile.

Stop and remove the test container when needed:

``` powershell
docker stop vak-life
docker rm vak-life
```

------------------------------------------------------------------------

## 9. Security scanning and deferred remediation

Docker Scout was used during the VAK.life exercise:

``` powershell
docker scout quickview vak-life:local
docker scout cves vak-life:local
docker scout recommendations vak-life:local
```

The reference image scan showed remaining vulnerabilities and policy
warnings. The team explicitly decided to defer vulnerability remediation
so local Dockerization could continue, and return to security hardening
before production deployment.

**This is a tracked deferral, not a security sign-off.** Do not
interpret a successful Docker build or a working local website as proof
that the image is secure.

Before production deployment:

-   Scan the final application image, not only the base image.
-   Review critical and high findings, affected packages, fixed
    versions, and exploitability.
-   Rebuild from refreshed base images and patched dependencies.
-   Verify the runtime is non-root.
-   Review secrets, exposed ports, image provenance/attestations, and
    supply-chain policy.
-   Record accepted residual risks with rationale and an owner.

Do not suppress findings merely to obtain a passing score.

------------------------------------------------------------------------

## 10. Common mistakes

  -----------------------------------------------------------------------
  Symptom                             Cause / correction
  ----------------------------------- -----------------------------------
  `unknown instruction: &&` during    A Dockerfile `RUN` command was
  build                               broken across lines incorrectly.
                                      Keep it on one line or use valid
                                      Dockerfile line continuations
                                      (`\`).

  PowerShell says `&&` is not a valid A Dockerfile instruction such as
  statement separator                 `RUN ...` was typed directly into
                                      PowerShell. Put `RUN` in the
                                      Dockerfile; run `docker build ...`
                                      in PowerShell.

  Build uses stale layers             Use `docker build --no-cache ...`
                                      only when a clean rebuild is
                                      needed; normal builds benefit from
                                      caching.

  `npm ci` fails                      Check that the lockfile matches
                                      `package.json` and is committed.

  `.next/standalone` missing          Check Next.js standalone
                                      configuration and build output.

  Container starts but site is        Check `docker ps`, `docker logs`,
  unreachable                         port mapping, and that the app
                                      listens on `0.0.0.0`.

  Vulnerability scan still reports    Inspect the final image's
  findings                            package-level report; an OS update
                                      does not fix every Node/npm or OS
                                      vulnerability.
  -----------------------------------------------------------------------

------------------------------------------------------------------------

## 11. Definition of done --- local Dockerization

Do not mark local Dockerization complete until all applicable checks
pass:

-   [ ] Docker and WSL are available on the development machine.
-   [ ] The project has a valid lockfile.
-   [ ] Framework production/standalone output is configured correctly.
-   [ ] `.dockerignore` is present and reviewed.
-   [ ] Multi-stage Dockerfile is present.
-   [ ] Docker image builds successfully.
-   [ ] Container starts successfully.
-   [ ] Application responds at the mapped local URL.
-   [ ] Logs show no startup errors.
-   [ ] Runtime user is non-root.
-   [ ] Environment variables and secrets are handled safely.
-   [ ] Security scan findings are reviewed or explicitly tracked for
    remediation.
-   [ ] Dockerfile and instructions are committed to Git.

------------------------------------------------------------------------

## 12. Reusability classification

  -----------------------------------------------------------------------
  Asset                   Classification          Reuse guidance
  ----------------------- ----------------------- -----------------------
  Multi-stage             Adaptable               Reuse for compatible
  Node/Next.js Dockerfile                         Next.js apps; adjust
  pattern                                         runtime, build scripts,
                                                  assets, and Node
                                                  version.

  `.dockerignore`         Adaptable               Review against each
  baseline                                        repository's required
                                                  build inputs.

  Build/run/inspect       Reusable                Change project name,
  commands                                        tag, and ports.

  Non-root runtime        Reusable                Check UID/GID conflicts
  pattern                                         and application file
                                                  permissions.

  VAK.life image tag and  Project-specific        Replace for each
  container name                                  project.

  VAK.life domain,        Project-specific        Never bake
  environment values,                             environment-specific
  deployment                                      secrets into the image.
  configuration                                   

  Security review         Reusable                Re-run for every image
  checklist                                       and release.
  -----------------------------------------------------------------------

------------------------------------------------------------------------

## 13. Next improvements for the reusable engineering boilerplate

After this workflow is validated across projects, consider extracting:

-   A framework-specific Dockerfile template.
-   A `.dockerignore` template.
-   A local Docker Compose template.
-   A health-check pattern.
-   A container build and scan GitHub Actions workflow.
-   A deployment script and rollback procedure.
-   A security-hardening checklist and vulnerability exception register.

Do not extract VAK.life-specific configuration as a universal default.
Keep project-specific values in environment configuration and deployment
documentation.

------------------------------------------------------------------------

## 14. VAK.life implementation record

**Completed and verified in the local development environment:**

-   Docker Desktop/WSL environment was available.
-   Next.js standalone output was configured as part of the
    Dockerization work.
-   `.dockerignore` and a multi-stage Dockerfile were created.
-   The image `vak-life:local` built successfully.
-   The container was started with port mapping `3000:3000`.
-   The user confirmed that the application worked at
    `http://localhost:3000`.

**Not covered by this completion record:**

-   Docker Compose setup.
-   GitHub Actions image build/publish workflow.
-   Deployment to the Dell PowerEdge T150.
-   Production reverse proxy, HTTPS, backups, monitoring, and rollback.
-   Completion of the deferred vulnerability remediation.

This record reflects the local test confirmed in this work session.
Verify the repository's current branch and commits before treating these
files as committed or deployed.

------------------------------------------------------------------------

**Guiding principle:** Build once, document it, automate it, and reuse
it---while keeping project-specific configuration separate.
