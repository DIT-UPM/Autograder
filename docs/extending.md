# Extending

The back end is built so that a new classroom platform or a new language is a new adapter, not a
change to the grading logic. Both live in
[`autograder-back`](https://github.com/DIT-UPM/autograder-back); read its `AGENTS.md` and
`CONTRIBUTING.md` first. Whatever you add must keep every invariant in [security](security.md),
with tests.

## Adding a language

A language is a `LanguagePlugin` (`application/ports/language_plugin.py`) and a sandbox image.

| Method | What it does |
|---|---|
| `load_tests(root, grader_dir, settings)` | Reads the visible tests of a template or prepared submission |
| `parse_tests(raw, hidden)` | Validates tests given inline; with `hidden`, refuses the types whose verdict student code could forge |
| `warnings(visible, hidden)` | What makes an assignment easy to game, for the teacher |
| `grader_files()` | Files the grader writes into `.grader/` of every submission, over the template's (the harness) |
| `run_tests(tests, folder, session, grader_dir)` | Runs the tests in a sandbox session and returns the outcomes |

The Python plugin (`infrastructure/python/plugin.py`) is the reference: it uses `student/engine.py`
both as the student's `check.py` engine and as the harness inside the sandbox.

What a new language needs:

1. **A sandbox image** (`sandbox/<language>/Dockerfile`) with the toolchain and an unprivileged
   user with uid 10001, published by `publish.yml` like `autograder-sandbox-python`, and pulled by
   a `sandbox` service in this repository's `docker-compose.yml`.
2. **The plugin**, and a way for the composition root to choose it per assignment (today
   `bootstrap.py` wires the Python plugin for every assignment, and `assignment.toml` has a
   `python` key): a language key in `assignment.toml`, and one sandbox image per language.
3. **The harness**: how a test runs in the sandbox without student code being able to change the
   verdict (security invariants 2 and 3). Compare outputs and values outside the sandbox.
4. **Student-side tooling**, so students can run the visible tests before pushing.
5. **The attack tests** in `tests/security/` for the new harness, written first.

## Adding a classroom platform

A platform is a `ClassroomPlatform` (`application/ports/classroom_platform.py`): where teachers
declare classrooms and assignments, who accepted each assignment, and where scores go.

| Method | |
|---|---|
| `check_access()` | Can the platform be read with the organization's credentials |
| `list_classrooms()`, `declared_assignments(classroom)` | What teachers declared |
| `student_repository(assignment, user)`, `student_repositories(assignment)` | Who accepted it, and where their code is |
| `result_record(report)` | The platform's record of one grading (attached to the Release) |
| `save_scores(classroom, scores)` | Writes a classroom's scores at once; never overwrites a teacher's manual score unless forced |

The Classroom 50 adapter (`infrastructure/classroom50/`) is the reference. Failures to reach the
platform raise `ExternalServiceError`; a classroom it does not have raises `ClassroomNotFound`.

The code itself is reached through a `CodeHost` (`application/ports/code_host.py`; GitHub today):
latest commit with its push time, download, publishing the result. A platform on another code
host needs both.

Organizations and their credentials come from the `Organizations` port: today, one GitHub token
per organization from the environment (`infrastructure/organizations.py`).

## Adding to the front end

New screens go in `autograder-front`'s `presentation/` layer, through a use case and a gateway;
every string through an i18n key in `en.json` and `es.json`. When the back end's API changes,
update `api/BACKEND_VERSION` and run `npm run api:update` there in the same release. Then update
the [versions table](deployment.md#versions) here.
