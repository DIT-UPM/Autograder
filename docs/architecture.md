# Architecture

How the pieces fit: the containers of a deployment, and the layers inside the back end and the
front end.

## The containers

| Service | Image | What it does |
|---|---|---|
| `front` | `ghcr.io/dit-upm/autograder-front` | nginx: serves the web application and proxies `/api/` to `back`, stripping the prefix |
| `back` | `ghcr.io/dit-upm/autograder-back` | The FastAPI service and its background workers, in one process |
| `sandbox` | `ghcr.io/dit-upm/autograder-sandbox-python` | Only pulls the image student code runs in, then exits |
| `docker-proxy` | `tecnativa/docker-socket-proxy` | The only way `back` reaches Docker |
| `postgres` | `postgres:16` | The whole state |
| `pgadmin` | `dpage/pgadmin4` | Optional database console (profile `admin`) |

Networks: `web` (front, back), `data` (back, PostgreSQL, pgAdmin), `docker_api` (back, proxy;
internal). See [security](security.md#the-deployment).

## What happens when a submission is graded

1. A job is queued: by a teacher's request (`POST .../grade`), or by push watching, which asks
   GitHub every interval which students pushed.
2. A worker in `back` takes it from the queue (in PostgreSQL), and asks GitHub for the head of
   the student's default branch and when it was pushed.
3. If that commit was already graded with the same tests (by the database, not by Releases), the
   job ends as "already graded", unless forced.
4. It downloads the template (cached) and the submission, and puts the template's `.grader/`
   folder and protected files over the student's copies, plus the grader's own `engine.py`.
5. It creates a sandbox container through the proxy (no network, no capabilities, read-only,
   limits), copies the submission in, runs the visible tests, and removes it. Hidden tests run the
   same way in a second container, on a fresh copy.
6. It compares outputs and returned values with the expected ones **outside** the sandbox.
7. It records the result in PostgreSQL, publishes a Release in the student's repository with the
   report and `result.json`, and queues the score.
8. Every `GRADER_SAVE_EVERY` seconds, the pending scores of each classroom are written to
   `classroom50/<classroom>/scores.json` in one `[skip ci]` commit, as a teacher's manual score.

## The back end

Python 3.12, FastAPI, PostgreSQL. Clean architecture (ports and adapters), with the dependency
rule `domain ← application ← infrastructure, api`, enforced with `import-linter`.

| Layer | What is there |
|---|---|
| `domain/` | Assignments, submissions, tests and their outcomes, jobs, scores, sessions, audit entries. No I/O. |
| `application/ports/` | What the use cases need from outside: `Organizations` (each organization's `ClassroomPlatform` and `CodeHost`), `Workspace`, `Sandbox`, `LanguagePlugin`, one store per aggregate, `Clock`. |
| `application/use_cases/` | One module per use case: sync, check and manage assignments, hidden tests, request and process grading, watch pushes, save scores, sessions, health, audit, recovering interrupted work. |
| `infrastructure/` | Adapters: `classroom50/` and `github/` (per organization, with its own token), `filesystem/` (the workspace), `docker/` (the sandbox), `python/` (the language plugin), `postgres/` (stores and migrations), settings, background workers. |
| `api/` | Routers, DTOs, presenters, authentication (bearer token or session cookie), error mapping to `{"code", "message", "params"}`. |
| `student/` | `engine.py` and `check.py`: the files copied into every assignment (MIT). `engine.py` is also the harness inside the sandbox. |
| `bootstrap.py` | Composition root. |

Everything is in one process: the API threads, the grading workers, the watcher and the score
saver. All state is in PostgreSQL, so the process can stop at any moment and resume.

## The front end

React and TypeScript, built with Vite, served as static files. The same layering:
`domain ← application ← infrastructure, presentation ← app`, enforced with ESLint.

| Layer | What is there |
|---|---|
| `domain/` | Types, hidden-test validation, small pure helpers |
| `application/` | Gateway interfaces and use cases |
| `infrastructure/` | The HTTP client (the only code that calls `fetch`), API gateways, and the API types generated from the back end's OpenAPI |
| `presentation/` | Pages, components and view models (TanStack Query) |
| `i18n/` | English (reference) and Spanish |
| `app/` | Composition root, router |

The browser keeps no secret: the administrator secret is exchanged for an `HttpOnly` session
cookie, and requests that change something send `X-Requested-With: autograder`. API errors are
translated by `code`.

## Repositories

| Repository | |
|---|---|
| [`Autograder`](https://github.com/DIT-UPM/Autograder) | This one: the stack, the scripts and the docs |
| [`autograder-back`](https://github.com/DIT-UPM/autograder-back) | The service, the student-side engine, the sandbox image |
| [`autograder-front`](https://github.com/DIT-UPM/autograder-front) | The web application |
| [`autograder-template-graded-exercise-python`](https://github.com/DIT-UPM/autograder-template-graded-exercise-python) | The example assignment and template |
