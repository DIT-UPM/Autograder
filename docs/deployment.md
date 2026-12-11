# Deployment

How to run the autograder on a server of your own: one deployment per teacher or teaching team,
serving one or more subjects. Each subject is a GitHub organization with its own Classroom 50.

```
browser ── HTTPS ──▶ your reverse proxy ──▶ front (nginx, :8080) ──/api──▶ back (:8000)
                                                                            │
                         PostgreSQL ◀────────────────────────────────────────┤
                         docker-proxy ──▶ Docker ──▶ one sandbox container per submission
                         GitHub (each organization with its own token) ◀───┘
```

## What you need

- A Linux server with Docker Engine 24 or later and the Compose plugin (`docker compose`), on
  amd64 or arm64. 2 CPUs and 4 GB of memory grade two submissions at a time comfortably
  (`GRADER_WORKERS`).
- Outgoing HTTPS to `api.github.com`, `github.com`, `codeload.github.com` and `ghcr.io`. GitHub
  never needs to reach the server: nothing listens for webhooks.
- A user on the server who can run Docker. Being in the `docker` group is equivalent to root on
  that machine: keep the server for this.
- For each organization, a GitHub account that owns it or administers it, to create its token.

## 1. Get the stack

Clone this repository at a release tag (each release pins the versions of every image; see
[Versions](#versions)):

```bash
git clone --branch v<version> https://github.com/DIT-UPM/Autograder.git
cd Autograder
scripts/setup.sh
```

`setup.sh` creates `.env` from `.env.example`, with a random administrator secret
(`GRADER_API_TOKEN`) and random database passwords, and the data folders. It never changes an
existing `.env`, so it is safe to run again. `.env` holds every secret: it is readable only by
you, and it is not in git.

## 2. One GitHub token per organization

The service reaches each organization with that organization's own token, and nothing else. In
`.env`:

```
GITHUB_ORGANIZATIONS=prog-2026,redes-2026
GITHUB_TOKEN_PROG_2026=github_pat_...
GITHUB_TOKEN_REDES_2026=github_pat_...
```

The variable is `GITHUB_TOKEN_` and the organization's name upper-cased, with every character
other than a letter or a digit as `_` (`prog-2026` reads `GITHUB_TOKEN_PROG_2026`).

Create each token on GitHub: **Settings → Developer settings → Personal access tokens →
Fine-grained tokens → Generate new token**, with:

| Field | Value |
|---|---|
| Token name | something like `autograder prog-2026` |
| Resource owner | **the organization** (not your account) |
| Expiration | the end of the semester, or the longest your organization allows |
| Repository access | **All repositories** (student repositories are created on the fly) |
| Repository permissions | **Contents: Read and write** (download code, create Releases, write `scores.json`); **Metadata: Read** (added on its own) |

Nothing else: no organization permissions, no other repository permissions.

- If the organization requires approval of fine-grained tokens (**Organization settings →
  Personal access tokens**), an owner must approve it before it works.
- A fine-grained token reaches one organization only. `GITHUB_TOKEN`, without a suffix, is the
  fallback for organizations without their own variable: a single classic token there works for
  all of them, but it carries all of its owner's permissions everywhere. Prefer one fine-grained
  token per organization.
- **Tokens expire.** Write down the dates and renew them before the semester starts. An
  organization whose token fails stops being graded and saved; the others go on. The web front
  end's **Organizations** page and `GET /health` show it.

`CLASSROOM50_CONFIG_REPO` (default `classroom50`) is the repository of each organization that holds
its Classroom 50 configuration.

## 3. Start

```bash
docker compose up -d
docker compose ps          # every service "healthy" or "running"; sandbox "exited (0)"
```

The first start pulls the images (the sandbox image too: the `sandbox` service only does that and
exits) and creates the database. Then open the web front end and log in with
`GRADER_API_TOKEN` from `.env`:

- **On the server itself, or through an SSH tunnel** (the default: both ports listen on
  `127.0.0.1` only):

  ```bash
  ssh -L 8080:127.0.0.1:8080 you@server     # then open http://localhost:8080
  ```

- **From the network:** put an HTTPS reverse proxy on the server in front of
  `127.0.0.1:8080` (the one your institution uses, or Caddy, nginx, Traefik). The session cookie
  is `Secure`: browsers only send it over HTTPS, or to `localhost`. Do not set `FRONT_BIND=0.0.0.0`
  without HTTPS in front. A minimal Caddy configuration:

  ```
  grader.example.org {
      reverse_proxy 127.0.0.1:8080
  }
  ```

The **Organizations** page shows whether each token works, and **Status** whether the database
and the sandbox image are ready. Continue with the [teacher guide](teacher-guide.md).

The API itself listens on `127.0.0.1:8000` (`BACK_BIND`, `BACK_PORT`): its interactive docs are at
`http://localhost:8000/docs` through an SSH tunnel. Automation can use it, or the same API under
`/api` of the front end, with `Authorization: Bearer <GRADER_API_TOKEN>`.

## Configuration

Every variable is in `.env.example`, commented. The ones you are most likely to change:

| Variable | Default | |
|---|---|---|
| `GRADER_WORKERS` | 2 | Submissions graded at the same time, each in its own container |
| `GRADER_SAVE_EVERY` | 60 | Seconds between score writes to Classroom 50 |
| `SUBMISSION_MAX_MB` | 50 | Largest repository accepted |
| `SANDBOX_MEMORY`, `SANDBOX_CPUS`, `SANDBOX_PROCESSES`, `SANDBOX_DISK` | `256m`, `1`, 128, `100m` | Limits of each sandbox container |
| `SESSION_HOURS` | 12 | How long a web session lasts |
| `FRONT_BIND`, `FRONT_PORT` | `127.0.0.1`, 8080 | Where the web front end listens |
| `BACK_BIND`, `BACK_PORT` | `127.0.0.1`, 8000 | Where the API listens |
| `POSTGRES_DATA_DIR`, `BACKUP_DIR` | `./data/...` | Host folders: the whole state, and the backups |
| `LOG_LEVEL` | `INFO` | |

After changing `.env`: `docker compose up -d` (it recreates what changed).

### Adding or removing an organization

Add it to `GITHUB_ORGANIZATIONS`, add its `GITHUB_TOKEN_<ORG>`, and run `docker compose up -d`.
Removing it from the list stops it being served; its assignments, jobs and scores stay in the
database, and come back if it is added again. (Doing this without a restart is planned.)

### Changing the administrator secret

Change `GRADER_API_TOKEN` in `.env` and `docker compose up -d`. Existing web sessions last until
they expire (`SESSION_HOURS`).

## Day to day

All the state is in PostgreSQL (`POSTGRES_DATA_DIR`): assignments, hidden tests, watch settings,
the queue, the grading history, pending scores, sessions and the audit log. Stopping and starting
resumes where it was: jobs left half-way are queued again, pending scores are written on the next
round, and watching continues from the last push it saw. A reboot works too: every service starts
again on its own.

```bash
scripts/stop.sh              # stop (--backup makes a backup first)
docker compose up -d         # start again
docker compose logs -f back  # what the service is doing
```

`stop.sh` stops the back end first, giving it up to 60 seconds to write the pending scores while
the database is still up, and removes any grading container left half-way.

### Backups

```bash
scripts/backup.sh                # dump into BACKUP_DIR, keeping the newest BACKUP_KEEP
scripts/backup.sh --with-env     # and a copy of .env (the secrets)
```

It can run while the service works. Every night, from the crontab of a user who can use Docker:

```
0 3 * * * /path/to/Autograder/scripts/backup.sh
```

Dumps contain the hidden tests: keep them as private as `.env`. Copy them off the server too.

### Restoring

```bash
scripts/restore.sh data/backups/grader-20261110-030000Z.dump
```

It backs up the current state first, empties the database, restores the dump and starts the
service again.

### Moving to another machine

On the new machine: clone this repository at the same tag, copy `.env`, run `scripts/setup.sh`,
`docker compose up -d`, and `scripts/restore.sh` with the latest dump. Then stop the old one
(`scripts/stop.sh`): two deployments with the same tokens would grade and write scores twice.

### Removing the service

```bash
scripts/destroy.sh             # final backup first; keeps BACKUP_DIR and .env
scripts/destroy.sh --no-backup # no final backup; keeps BACKUP_DIR and .env
scripts/destroy.sh --purge     # removes everything, backups and .env included
```

It removes the containers, networks, the autograder's images and the data folders, after you type
`delete`. Nothing in GitHub is touched: the scores in Classroom 50 and the Releases in the student
repositories stay.

## Versions

Each release of this repository pins one version of every image in `docker-compose.yml`, tested
together:

| `Autograder` | `autograder-back` and `autograder-sandbox-python` | `autograder-front` | Engine (`engine.py`) |
|---|---|---|---|
| 0.1.0 | 0.2.1 | 0.1.0 | 2.0.0 |

Third-party images (PostgreSQL 16, the Docker socket proxy, pgAdmin) are pinned by digest.

### Upgrading

```bash
scripts/backup.sh
git fetch --tags && git checkout v<new version>
docker compose up -d           # pulls the new images, migrates the database on start
```

Read the release notes first. Migrations only add to the database; to go back, check out the
previous tag and restore the backup made before upgrading.

## Optional: pgAdmin

A web console for the database, on `127.0.0.1:5050` (`PGADMIN_PORT`), with `PGADMIN_EMAIL` and
`PGADMIN_PASSWORD` from `.env`:

```bash
docker compose --profile admin up -d
```

Connect it to host `postgres`, database and user `grader`, password `POSTGRES_PASSWORD`.

## Troubleshooting

| Symptom | Where to look |
|---|---|
| An organization shows "Token fails" | The error next to it. Expired token, not approved by the organization, or missing Contents permission. Fix `.env`, `docker compose up -d`, then **Check the tokens again**. |
| Status: sandbox image "no" | `docker compose up sandbox` pulls it again. |
| Status: "Docker not reachable" | `docker compose ps docker-proxy`; the Docker socket must be at `/var/run/docker.sock`. |
| Login says the secret is wrong | It is `GRADER_API_TOKEN` in `.env`, as the back end read it when it started. After 5 wrong attempts in 15 minutes, logins are refused for a while. |
| Login works over HTTP on another host name but the session is lost at once | The cookie is `Secure`: use HTTPS (or an SSH tunnel to `localhost`). |
| Jobs end in "error" | The job's page in the front end shows why; `docker compose logs back` has the details. |
