# Autograder

Grades students' Python assignments on your own server and records the scores in
[Classroom 50](https://github.com/foundation50/classroom50), without GitHub Actions. Built at the
Departamento de Ingeniería de Sistemas Telemáticos (DIT), Universidad Politécnica de Madrid.

- Each teacher or teaching team runs their own deployment, serving one or more subjects: each
  subject is a GitHub organization with its own Classroom 50, reached with its own token.
- Student code runs in a throw-away container without network, one per submission.
- Students get a report as a Release in their repository; the score goes to Classroom 50 as a
  teacher's manual score. Pushes spend no Actions minutes.
- Hidden tests that students never see, and a design that keeps the grade trustworthy although the
  source code is public ([security](docs/security.md)).
- A web front end in English and Spanish, and an HTTP API for automation.

This repository holds the deployment stack and the documentation. The code is in
[`autograder-back`](https://github.com/DIT-UPM/autograder-back) and
[`autograder-front`](https://github.com/DIT-UPM/autograder-front); the example assignment and
template is
[`autograder-template-graded-exercise-python`](https://github.com/DIT-UPM/autograder-template-graded-exercise-python).

## Quick start

On a Linux server with Docker and the Compose plugin:

```bash
git clone --branch v<version> https://github.com/DIT-UPM/Autograder.git && cd Autograder
scripts/setup.sh                  # .env with random secrets, and the data folders
$EDITOR .env                      # your organizations and one GitHub token for each
docker compose up -d
ssh -L 8080:127.0.0.1:8080 you@server   # from your computer; then open http://localhost:8080
```

Log in with `GRADER_API_TOKEN` from `.env`. The whole procedure, tokens included, is in
[deployment](docs/deployment.md).

## Documentation

| | |
|---|---|
| [Deployment](docs/deployment.md) | Server, a GitHub token per organization, first start, backups, upgrades, versions |
| [Teacher guide](docs/teacher-guide.md) | Templates and tests, Classroom 50, hidden tests, grading, scores |
| [Security](docs/security.md) | Threat model, invariants, known attacks and their tests, residual risks |
| [Architecture](docs/architecture.md) | The containers, and the layers of the back end and the front end |
| [Extending](docs/extending.md) | Adding a language or a classroom platform |
| [End-to-end test](docs/end-to-end-test.md) | The acceptance test of a release |

## Versions

| `Autograder` | Back end and sandbox | Front end |
|---|---|---|
| 0.1.0 | 0.2.1 | 0.1.0 |

Details in [deployment](docs/deployment.md#versions).

## License

[GNU AGPL-3.0-or-later](LICENSE). The student-side files of the template and the engine are MIT,
as each repository states.
