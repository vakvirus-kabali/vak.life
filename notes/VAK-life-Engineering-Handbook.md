# VAK.life Engineering Handbook

## Local development, Dockerization and environment management

**Edition:** Stage 1--5 implementation record\
**Project:** VAK.life\
**Repository:** `vakvirus-kabali/vak.life`\
**Framework:** Next.js\
**Development machine:** Kabali (Windows, WSL 2 and Docker Desktop)\
**Production host:** Dell PowerEdge T150 (deployment not yet started)\
**Domain management:** Hostinger  
**Implementation reference:** [GitHub pull request](https://github.com/vakvirus-kabali/vak.life/pull/1)

> This handbook records the commands, files and procedures implemented
> or documented through the Dockerization and environment-management
> phase. It is the working reference for the next stages. Stage 6
> onwards will be added when implemented and verified.

------------------------------------------------------------------------

# 1. Infrastructure overview

  Component             Responsibility
  --------------------- ---------------------------------------------
  Kabali                Local development and Docker testing
  GitHub                Source control, branches and pull requests
  GitHub Actions        Planned CI/CD automation
  Dell PowerEdge T150   Intended production hosting server
  Hostinger             Domain management for `vak.life`
  Next.js               Web application framework
  Docker                Builds and runs application containers
  Docker Compose        Configures and manages application services

Planned delivery path:

``` text
Kabali → Git branch → GitHub → GitHub Actions
      → Dell PowerEdge T150 → Docker → VAK.life
```

GitHub Actions and production deployment are future stages; they are not
claimed as completed here.

# 2. Environment checks

Run these commands in PowerShell:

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

Purpose: - `wsl --status` and `wsl --version`: check WSL
configuration. - `docker --version`: check the Docker CLI. -
`docker compose version`: check the Compose plugin. - `docker info`:
verify Docker Engine connectivity. - `node -v` and `npm -v`: check
Node.js and npm. - `git --version`: check Git.

Move to the project directory:

``` powershell
cd D:\APPs\vak.life
Get-Location
```

# 3. Git workflow and pre-deployment checks

Before making changes:

``` powershell
git remote -v
git branch --show-current
git status
git log -1 --oneline
git branch -a
```

Refresh remote information:

``` powershell
git fetch origin
git status -sb
git log -5 --oneline --decorate
```

Inspect project files and expected Docker configuration:

``` powershell
Get-ChildItem
Test-Path Dockerfile
Test-Path docker-compose.yml
Test-Path compose.yaml
Test-Path .dockerignore
```

Review changes before committing:

``` powershell
git diff
git add <file-or-folder>
git diff --cached
git commit -m "Describe the change"
git push -u origin <feature-branch>
```

Use feature branches and pull requests for protected branches. Do not
force-push protected branches.

# 4. `package.json` scripts reference

These are the exact 12 scripts in the `package.json` implementation
covered by the GitHub changes. Keep this section synchronized whenever
the scripts in `package.json` change.

```json
{
  "scripts": {
    "dev-server": "next dev",
    "build": "next build",
    "start": "next start",
    "lint": "eslint",
    "docker:build": "docker compose build",
    "docker:config": "docker compose config",
    "docker:up": "docker compose up -d --build",
    "docker:down": "docker compose down",
    "docker:ps": "docker compose ps",
    "docker:logs": "docker compose logs -f",
    "branch:protect": "node scripts/protect-branch.mjs",
    "branch:protect-apply": "node scripts/protect-branch.mjs --apply"
  }
}
```

## Script explanations

| `package.json` script | Exact command | Purpose |
|---|---|---|
| `dev-server` | `next dev` | Starts the Next.js development server. |
| `build` | `next build` | Builds the application for production. |
| `start` | `next start` | Starts the standard Next.js production server. |
| `lint` | `eslint` | Runs the project's ESLint checks. |
| `docker:build` | `docker compose build` | Builds the Docker image using Compose. |
| `docker:config` | `docker compose config` | Validates and displays the resolved Compose configuration. |
| `docker:up` | `docker compose up -d --build` | Builds and starts the Compose services in the background. |
| `docker:down` | `docker compose down` | Stops and removes Compose containers and the default network. |
| `docker:ps` | `docker compose ps` | Displays Compose container status and health. |
| `docker:logs` | `docker compose logs -f` | Follows logs from the Compose services. |
| `branch:protect` | `node scripts/protect-branch.mjs` | Runs the branch-protection script in preview mode; makes no changes. |
| `branch:protect-apply` | `node scripts/protect-branch.mjs --apply` | Applies the branch-protection policy and verifies the resulting settings. |

### Running the scripts

```powershell
# Development and quality checks
npm run dev-server
npm run lint

# Production build and standard Next.js start
npm run build
npm run start

# Docker Compose workflow
npm run docker:config
npm run docker:build
npm run docker:up
npm run docker:ps
npm run docker:logs
npm run docker:down

# GitHub branch-protection workflow
npm run branch:protect
npm run branch:protect-apply
```

The branch-protection apply command requires `GITHUB_TOKEN` to be set
securely in the current PowerShell session. Run the preview command
first. Never place the token in `package.json` or commit it.

`npm ci` is the dependency-install command used by the Docker build; it
is not a script entry in the `package.json` `scripts` object. The
container's production runtime starts the generated standalone
`server.js`; it does not use the `start` script above.

# 5. Dockerization

## 5.1 Files introduced or updated

  ------------------------------------------------------------------------------------------------------
  File                                                   Purpose                 Reuse classification
  ------------------------------------------------------ ----------------------- -----------------------
  `Dockerfile`                                           Multi-stage production  Adaptable
                                                         image                   

  `.dockerignore`                                        Excludes unnecessary    Reusable baseline
                                                         and sensitive           
                                                         build-context files     

  `compose.yaml`                                         Defines the local web   Adaptable
                                                         service, ports,         
                                                         environment and health  
                                                         check                   

  `next.config.ts`                                       Enables Next.js         Adaptable
                                                         standalone output       

  `package.json`                                         Adds Docker and         Adaptable
                                                         branch-protection       
                                                         commands                

  `.env.example`                                         Documents non-secret    Reusable pattern
                                                         environment values      

  `.gitignore`                                           Ignores real env files  Reusable pattern
                                                         but allows the example  

  `notes/dockerization-handbook.md`                      Reusable Docker         Reusable reference
                                                         procedure               

  `notes/dev-ops.md`                                     Environment commands    Adaptable
                                                         and deployment          
                                                         architecture            

  `scripts/project-predeployment-checklist-script.txt`   Preflight commands      Reusable

  `scripts/protect-branch.mjs`                           GitHub                  Adaptable
                                                         branch-protection       
                                                         automation              

  `src/app/page.tsx`                                     VAK.life page content   Project-specific
  ------------------------------------------------------------------------------------------------------

## 5.2 Next.js standalone output

The project configuration enables:

``` typescript
output: "standalone",
```

This makes Next.js generate `.next/standalone`, which is copied into the
production container. Preserve the other existing `next.config.ts`
options.

## 5.3 Dockerfile

The Dockerfile uses three stages:

1.  `deps`: installs dependencies using `npm ci`.
2.  `builder`: copies source files and runs the production build.
3.  `runner`: copies only the standalone runtime and required assets,
    then runs as a non-root user.

Reference Dockerfile:

``` dockerfile
FROM node:26-trixie-slim AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci

FROM node:26-trixie-slim AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

FROM node:26-trixie-slim AS runner
WORKDIR /app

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

The non-root runtime is an intentional security measure. OS package
upgrades do not guarantee that all vulnerabilities are fixed; scan the
final image before production.

## 5.4 `.dockerignore`

The phase configuration excludes local dependencies, build output, Git
metadata, environment files and other unnecessary files:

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

Review the exclusions for every new project. Do not exclude files needed
during the build.

## 5.5 Build and inspect the image

Run from the repository root:

``` powershell
docker build -t vak-life:local .
docker build --no-cache -t vak-life:local .
docker images
docker image inspect vak-life:local
```

The first command builds the local image. `--no-cache` forces Docker to
rebuild layers rather than reuse cached layers.

## 5.6 Optional one-time smoke test

``` powershell
docker run -d --name vak-life -p 3000:3000 vak-life:local
docker ps
docker logs vak-life
```

Open `http://localhost:3000`.

Remove the manually created test container before switching to Compose:

``` powershell
docker stop vak-life
docker rm vak-life
```

For normal project operation, use Compose consistently rather than
mixing manual `docker run` containers with Compose-managed containers.

# 6. Docker Compose

The phase uses `compose.yaml` with one service named `web`.

Configuration summary: - Builds from the repository's `Dockerfile`. -
Tags the image `vak-life:local`. - Maps host port `3000` to container
port `3000`. - Loads the local `.env` file. - Sets `NODE_ENV`, `PORT`
and `HOSTNAME`. - Uses `restart: unless-stopped` and `init: true`. -
Checks the app over HTTP on port 3000.

Core Compose commands:

``` powershell
# Validate configuration
docker compose config

# Build the image
docker compose build

# Build and start in the background
docker compose up -d --build

# Show container and health status
docker compose ps

# Follow all service logs
docker compose logs -f

# Follow only the web service
docker compose logs -f web

# Restart the service
docker compose restart

# Stop and remove containers and the default network
docker compose down
```

A `healthy` status means the configured health check is passing. It does
not replace checking that important application pages and user flows
work.

## 6.1 npm shortcuts for Docker

Run the Compose shortcuts defined in `package.json`:

``` powershell
npm run docker:build
npm run docker:config
npm run docker:up
npm run docker:down
npm run docker:ps
npm run docker:logs
```

Their exact definitions and explanations are listed in Section 4 so
that the handbook maintains one authoritative script reference.

# 7. Environment variables and secrets

The committed `.env.example` contains non-secret runtime settings:

``` dotenv
NODE_ENV=production
PORT=3000
HOSTNAME=0.0.0.0
```

The ignore pattern is:

``` gitignore
.env*
!.env.example
```

This ignores real `.env` files while allowing `.env.example` to be
committed. Compose reads the local `.env` file through `env_file`.

Check that a real `.env` is not tracked:

``` powershell
git check-ignore -v .env .env.example
git ls-files -- .env
git log --all --oneline -- .env
```

Expected result: - `.env` is ignored. - `.env.example` is allowed. -
`git ls-files -- .env` returns no tracked `.env`. - The history check
shows no committed real `.env`.

Never put real credentials in `.env.example`, Dockerfiles, Compose
files, documentation or Git. Do not paste tokens into chat.

# 8. GitHub branch protection

File: `scripts/protect-branch.mjs`\
Classification: **Adaptable**.

The script: - Reads `GITHUB_TOKEN` from the environment. - Detects the
repository owner/name from the `origin` Git remote. - Reads the
repository's default branch. - Also targets the `dev` branch. - Confirms
each branch exists. - Runs in preview mode unless `--apply` is
supplied. - Applies the protection policy and reads it back for
verification when applied.

Policy configured in this phase: - Enforce rules for administrators. -
Require pull requests (zero required approving reviews in the current
policy). - Dismiss stale reviews. - Require linear history. - Disable
force pushes and branch deletion. - Require conversation resolution. -
No required CI status checks yet (`required_status_checks: null`).

## 8.1 Set the token securely in PowerShell

``` powershell
$secure = Read-Host "Enter GitHub token" -AsSecureString
$env:GITHUB_TOKEN = [System.Net.NetworkCredential]::new("", $secure).Password
```

Do not display or share the token. It needs suitable repository
administration permissions to change branch protection.

## 8.2 Preview, apply and clear

``` powershell
# Preview/check branches; does not apply protection
npm run branch:protect

# Apply protection and verify the API response
npm run branch:protect-apply

# Remove token from this PowerShell session
Remove-Item Env:GITHUB_TOKEN
```

The required status checks are intentionally not configured until the CI
workflow exists and the exact check name is known.

# 9. Docker security scanning

Commands documented for this phase:

``` powershell
docker scout quickview vak-life:local
docker scout cves vak-life:local
docker scout recommendations vak-life:local
```

Use these to review image security information, vulnerability findings
and available recommendations. Findings must be assessed against the
exact image intended for release.

**Recorded limitation:** vulnerability remediation was deferred during
the local Dockerization phase. This is not a security sign-off. Re-scan
and review critical/high findings before production deployment.

# 10. Phase verification record

The project owner reported that: - The local Docker image built
successfully as `vak-life:local`. - Compose started the `web` service. -
The container appeared as `vaklife-web-1`. - The container reached
`healthy` status. - The application was accessible at
`http://localhost:3000`. - Docker npm shortcuts were used for routine
operations.

This verifies the local Docker workflow as reported. It does not
establish that the application has been deployed to the Dell T150.

# 11. Reuse register

  -----------------------------------------------------------------------
  Asset                   Classification          Reuse guidance
  ----------------------- ----------------------- -----------------------
  Environment and Git     Reusable                Apply to future
  preflight commands                              projects

  `.dockerignore`         Reusable                Adjust for project
  baseline                                        build inputs

  `.env.example` and      Reusable                Keep secrets external
  ignore pattern                                  

  Node/Next.js            Adaptable               Adjust framework,
  multi-stage Dockerfile                          runtime and build
                                                  output

  Compose service pattern Adaptable               Adjust ports, health
                                                  route and environment

  npm Docker shortcuts    Adaptable               For npm projects using
                                                  Compose v2

  Branch-protection       Adaptable               Review branch targets,
  script                                          permissions and policy

  Pre-deployment          Reusable                Extend for each
  checklist                                       environment

  VAK.life page and brand Project-specific        Keep in VAK.life
  content                                         
  -----------------------------------------------------------------------

------------------------------------------------------------------------

## Handbook maintenance

This is a living engineering record. For each new stage, add: 1. Files
created or changed. 2. Exact commands used and what they do. 3. Tests
and verification results. 4. Source reference link, when useful. 5. Outstanding risks or deferred work. 6. Reuse classification.

**Next planned section:** Stage 6 --- GitHub Actions CI/CD. Add it only
after implementation and verification.
