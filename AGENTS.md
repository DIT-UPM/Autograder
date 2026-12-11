# AGENTS.md: Autograder

Rules for anyone changing this repository, people and coding agents alike. They come from the
project plan; when the plan and the repository disagree, stop and ask the maintainer instead of
improvising.

## What this is

The deployment stack and the documentation of the DIT-UPM autograder, a service that grades
students' programming assignments (Classroom 50 and Python for now) in isolated containers and
records the scores in Classroom 50. Each teacher or teaching team runs their own deployment; one
deployment serves several subjects, each a GitHub organization with its own Classroom 50.

Related repositories (all public, in the `DIT-UPM` organization):

- `autograder-back`: the FastAPI service, the student-side engine (`engine.py`, `check.py`) and the
  Python sandbox image. Published to `ghcr.io/dit-upm/autograder-back` and
  `ghcr.io/dit-upm/autograder-sandbox-python`.
- `autograder-front`: the React + TypeScript web application, served by nginx, which proxies
  `/api` to the back end. Published to `ghcr.io/dit-upm/autograder-front`.
- `autograder-template-graded-exercise-python`: the example assignment and template (MIT).

## Layout

```
docker-compose.yml     # published images, pinned versions
.env.example           # every variable documented
scripts/               # setup, backup, restore, stop, destroy; check-pins, smoke-test (CI)
docs/
  deployment.md        # server, a GitHub token per organization, first start, upgrades
  teacher-guide.md     # create an assignment, hidden tests, grading, scores
  security.md          # threat model, invariants and residual risks
  architecture.md      # layers, ports, how the pieces talk
  extending.md         # adding a platform or a language
  end-to-end-test.md   # the full manual test
```

## Rules for this repository

- Images are pinned by version in `docker-compose.yml`, never `latest`. Keep the compatibility
  table (which front and back versions go together) up to date.
- Docs are updated in the same pull request as the behaviour they describe, here or in the
  repository that changes.
- The stack never builds images: it pulls the published ones, the sandbox image included.
- Scripts are bash, pass `shellcheck`, are safe to re-run, and ask before destroying data. They
  never need `sudo`: what needs root (the containers' data folders) runs in a throw-away
  container of the stack's PostgreSQL image.
- Releases: a tag `v<version>` of this repository pins a tested set of images. Before tagging,
  run `docs/end-to-end-test.md` and update the versions tables (`README.md`,
  `docs/deployment.md`).

## Language

English for everything: docs, comments, scripts, commit messages.

## Security invariants

The source code is public and the grade must stay trustworthy anyway. No change, to the code or to
the deployment, may weaken these (details in `docs/security.md`):

1. What decides a score never comes from the student's repository.
2. The expected results of hidden tests never enter the sandbox.
3. Nothing in the student repository can change how a test runs.
4. Hidden tests are never revealed to students.
5. The state of record is the database, never anything a student can write.
6. Student code runs only in the sandbox, with bounded CPU, memory, processes, disk, output and
   time. The back end reaches Docker only through the socket proxy, never the socket itself.
7. No secrets in any repository. Secrets only in the deployment's `.env` or secret files;
   `.env.example` holds placeholders only.

## Material

No secrets and no real course material, ever. Examples in the docs come only from the example
assignment.

## Testing

- Every script change is tried on a throw-away deployment before the pull request.
- CI (`.github/workflows/ci.yml`) runs `shellcheck`, validates the Compose file, checks every
  image is pinned (`scripts/check-pins.sh`), and starts the whole stack with the pinned images and
  runs `scripts/smoke-test.sh`, a backup, a restore and a destroy.
- `docs/end-to-end-test.md` is the acceptance test of a release; run it on a real deployment.
- In workflows, pin actions by commit SHA, start from `permissions: {}`, and never interpolate
  `${{ }}` expressions straight into `run:` scripts.

## Git

- One branch and one pull request per task. Never push to `main` directly.
- Conventional commit messages (`feat: ...`, `fix: ...`, `docs: ...`, `chore: ...`).
- Never force-push, rewrite history, delete branches or change repository settings without the
  maintainer's explicit approval.

## Licensing

GNU AGPL-3.0-or-later. Scripts carry `# SPDX-License-Identifier: AGPL-3.0-or-later` after the
shebang.

## Running

```bash
scripts/setup.sh          # creates .env (random secrets) and the data folders
docker compose up -d
scripts/smoke-test.sh     # checks the running stack
```

Everything else is in `docs/deployment.md`.
