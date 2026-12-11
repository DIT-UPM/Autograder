# Teacher guide

How to grade a Python assignment with the autograder, from creating it to the scores in
Classroom 50. It assumes a deployment that serves your organization ([deployment](deployment.md)).

Students see nothing new: they accept the assignment in Classroom 50, push their work, and find
the result as a Release in their repository. Their score appears in Classroom 50 like a score you
entered by hand.

```
student ── push ──▶ student repository (no workflows: spends no Actions minutes)
                          │
       autograder ◀───────┘  on request, or on every push if watching is on
           │
           ├─ runs the tests in a sandbox container without network
           ├─▶ Release "Grading: 7/9" in the student repository (what the student sees)
           └─▶ score in classroom50/<classroom>/scores.json (what Classroom 50 shows)
```

## 1. The template

Every assignment starts from a template repository: the starting files for students, plus a
`.grader/` folder with the tests. Start from
[`autograder-template-graded-exercise-python`](https://github.com/DIT-UPM/autograder-template-graded-exercise-python)
(**Use this template**), which uses every test type.

```
exercise_01.py, ...       what students complete
data/...                  input files, if any
check.py                  students run it to check their work, with the visible tests
.grader/
  assignment.toml         configuration
  tests.json              the visible tests (Classroom 50 format)
  engine.py               the grading engine; check.py uses it
  test_*.py               pytest tests, if any
```

`assignment.toml`:

```toml
[assignment]
name = "Lab 1"                 # shown to teachers
python = "3.12"
tests = "tests.json"           # relative to .grader/
protected = ["data/*.txt"]     # always taken from the template, even if the student changes them
```

The grader always uses the template's `.grader/` folder and protected files, never the student's
copies: changing them gains nothing. **Never add `.github/workflows/` to a template**: GitHub
copies it into every student repository, and each push would spend Actions minutes.

`engine.py` and `check.py` come from the `autograder-back` Release that matches the deployment
(see the [versions](deployment.md#versions)); copy both, and do not edit them.

### Test types

Tests use the Classroom 50 format: a JSON array, each test with a unique `name`, a `type`, the
command to `run`, and its `points`.

| `type` | Passes when | Fields |
|---|---|---|
| `io` | The program's output, given `input`, matches `expected` | `input`, `expected`, `comparison`: `included` (default: the output contains it), `exact`, or `regex` |
| `run` | The command ends with exit code 0 | |
| `function` | A function returns the expected value | `function`, `args`, `kwargs`, `expected`, `tolerance` (for numbers) |
| `python` | A pytest file passes | `run`: `python -m pytest -q .grader/test_x.py` |

Every test may set `timeout` (seconds, 10 by default, at most 600) and `setup` (a command run
before it).

```json
[
  {"name": "Exercise 1 · greets Ana", "type": "io", "run": "python exercise_01.py",
   "input": "Ana\n", "expected": "Hello, Ana.", "points": 1},
  {"name": "Exercise 3 · 37.5 °C", "type": "function", "run": "exercise_03.py",
   "function": "celsius_to_fahrenheit", "args": [37.5], "expected": 99.5, "tolerance": 1e-9,
   "points": 1}
]
```

Students can read the visible tests, so they can pass them by printing or returning what they
expect. That is fine for practice; **what keeps the grade honest is hidden tests** (step 4).

## 2. The assignment in Classroom 50

Create the assignment in Classroom 50 as usual, from the template, with two options:

- **Grading: Manual**, with the assignment's points.
- **Do not use the built-in autograder.** Student repositories are then exact copies of the
  template, without workflows, and pushes trigger nothing in Actions.

The autograder only grades individual assignments.

## 3. Bring it into the autograder

In the web front end, **Organizations → your organization → your classroom**:

- **Sync with Classroom 50 → See the changes**: lists what would be added, updated, skipped (and
  why: for example, it still uses the built-in autograder) and no longer declared. **Apply** does
  it. Assignments start with push watching off.
- Assignments Classroom 50 no longer declares are only removed if you tick that option, because
  removing an assignment removes its hidden tests too.
- **Add an assignment by hand** is for the rare case sync cannot bring one in. The assignment
  still has to exist in Classroom 50.

Either way the service checks that the assignment exists in Classroom 50, is individual, and that
the template's tests load. Warnings show next to the assignment: for example, when the points do
not add up to the ones Classroom 50 expects, or most of them come from visible pytest tests.

## 4. Hidden tests

On the assignment's page, **Hidden tests**: tests only the autograder knows, in the same format as
`tests.json`, with `input` and `expected` written inline. They run in a sandbox of their own, on a
fresh copy of the submission. In their Release students see whether each hidden test passed, but
not its input, its expected output or their own output.

- Types `io`, `run` and `function`; not `python`, because student code runs inside pytest and can
  change what it reports.
- `function` tests are the strongest: the student's function is called in the sandbox, but the
  returned value is compared outside it, so the expected value never reaches student code.
- The editor checks them as you type; the service checks them again when you save. Names cannot
  repeat the visible tests' names.
- Changing them makes submissions already graded be graded again. Every change goes to the
  audit log (names and points, never inputs or expected outputs).

## 5. Grade

On the assignment's page, **Grade**:

- **Every student** who accepted the assignment, or **some**, chosen from the list or typed.
- **Last commit pushed before** a date and time: grades what was pushed on time. Dates are
  GitHub's push times, not the commits' own dates, which students can set.
- **Grade again** (force): a commit already graded with the same tests is not graded again
  unless you tick this. Forced grading goes to the audit log.

Or turn on **Push watching**: every interval (2 minutes by default) the service checks which
students pushed and grades them. **Check for new pushes now** does one round at once.

## 6. Follow it

- **Jobs**: every grading, with filters (organization, classroom, assignment, student, status). A
  job's page shows the score, the result of each test (hidden ones included: only you see this
  page), the commit, whether it was late, the Release, and the error if it failed.
- **Scores**: scores are written to Classroom 50 in batches (every minute by default), in one
  commit per classroom. The page lists those waiting; **Write the pending scores now** does it at
  once.
- A score you entered by hand in Classroom 50 is never overwritten by grading again (it shows as
  "kept"), unless the grading was forced.
- **Audit log**: hidden test changes, removed assignments and forced grading, with when.
- **Status**: the database, the sandbox image, failing tokens, the queue.

## What students see

A Release in their repository for every graded commit: the score, a table with each test, and for
the failed visible tests what was typed, what was expected and what their program printed, with
the first difference marked. For hidden tests, only whether they passed. They can run the visible
tests themselves before pushing, with `python check.py`.

The Release is only a report: students can delete it, but the score that counts is the one in
Classroom 50.

## Automation

Everything in the web front end is also in the API, documented at `/docs` on the API's port
([deployment](deployment.md#3-start)). Send the administrator secret as
`Authorization: Bearer <secret>`. For example:

```bash
API=http://localhost:8000 AUTH="Authorization: Bearer $GRADER_API_TOKEN"
A=$API/organizations/prog-2026/classrooms/group-a/assignments/lab-1

curl -H "$AUTH" -X POST $API/organizations/prog-2026/assignments/sync \
     -H 'Content-Type: application/json' -d '{"dry_run": true}'
curl -H "$AUTH" -X POST $A/grade -H 'Content-Type: application/json' \
     -d '{"until": "2026-11-15T22:59:00Z"}'
curl -H "$AUTH" "$API/jobs?organization=prog-2026&status=error"
```

## Limits

- Individual assignments only.
- If grading a push fails (GitHub not answering, say), it is not retried until the next push:
  check **Jobs** with status "error" and grade again.
- Python only, for now ([extending](extending.md)).
