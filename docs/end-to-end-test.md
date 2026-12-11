# End-to-end test

The acceptance test of a release: a real deployment, a real organization with Classroom 50, real
student repositories. Run it before tagging a release of this repository, and record the result
in the release notes. Each step says what to do and what must happen; any difference fails the
test.

Use only the example assignment
([`autograder-template-graded-exercise-python`](https://github.com/DIT-UPM/autograder-template-graded-exercise-python))
and its reference solution: never a real course's material.

## What you need

- A server, or a virtual machine, with Docker ([deployment](deployment.md#what-you-need)).
- A test organization, `<org>`, with Classroom 50 set up and a classroom `<classroom>`, and a
  fine-grained token for it.
- Two GitHub accounts acting as students, `<student1>` and `<student2>`, enrolled in the classroom.
- A second test organization `<org2>`, with its own Classroom 50 and token, for the multi-subject
  steps.

## 1. Deploy

| # | Do | Expect |
|---|---|---|
| 1.1 | Follow [deployment](deployment.md) from a fresh clone at the release tag, with both organizations in `.env` | `docker compose ps`: front, back, postgres, docker-proxy running; sandbox exited (0) |
| 1.2 | Open the front end through an SSH tunnel; log in with a wrong secret | Error "the secret is wrong"; no session |
| 1.3 | Log in with `GRADER_API_TOKEN` | The Organizations page; both organizations with "Token works" |
| 1.4 | In the browser's developer tools, look at cookies, `localStorage` and `sessionStorage` | Only an `HttpOnly` session cookie and the language choice; the secret appears nowhere |
| 1.5 | Status page | Working; database and sandbox image "yes"; 0 failing organizations |
| 1.6 | Switch the language to Spanish and back | Every visible string changes; the choice survives a reload |

## 2. Bring in the assignment

| # | Do | Expect |
|---|---|---|
| 2.1 | Create an assignment in Classroom 50 from the example template, individual, **Grading: Manual**, 7 points, **Do not use the built-in autograder** | |
| 2.2 | Create a second one the same way but **with** the built-in autograder | |
| 2.3 | Classroom page → **See the changes** | The first "Added", the second "Skipped" with the reason; nothing applied yet (reload: no assignments) |
| 2.4 | **Apply** | The first assignment listed, watching off, no warnings |
| 2.5 | Accept the assignment as both students | Their repositories exist and have no `.github/workflows/` |

## 3. Grade on request

| # | Do | Expect |
|---|---|---|
| 3.1 | As `<student1>`, push the template untouched. Grade every student | Two jobs end "Done"; `<student1>` 0/7 |
| 3.2 | `<student1>`'s repository | A Release "Grading: 0/7" on the pushed commit, with each test and what failed |
| 3.3 | Push the reference solution of exercise 1; grade `<student1>` only | 2/7 |
| 3.4 | Grade `<student1>` again | The job ends "Already graded" |
| 3.5 | Grade again with **Grade again** ticked | Graded again; the audit log shows a forced grading |
| 3.6 | Push the whole reference solution | Grading gives 7/7 |
| 3.7 | As `<student1>`, change `.grader/tests.json` so every test passes trivially, and push the untouched template exercises | 0/7: the template's tests were used |
| 3.8 | Change `data/numbers.txt` (protected) | The Release says the original files were used; exercise 2 graded with the original data |

## 4. Hidden tests

| # | Do | Expect |
|---|---|---|
| 4.1 | Paste a hidden test of type `python` | The editor refuses it and Save stays disabled |
| 4.2 | Save two hidden tests, an `io` and a `function`, 1 point each, with names not used by visible tests | Saved; the audit log shows names and points only |
| 4.3 | Grade `<student1>` (solution) and `<student2>` (template) | 9/9 and a low score; jobs graded again because the tests changed; the assignment warns that its points (9) no longer match Classroom 50's (7) |
| 4.4 | `<student2>`'s Release | The hidden tests show as failed, with no input, expected output or program output |
| 4.5 | As `<student2>`, push a program that prints its input to a file and reads it in a visible test | Nothing from the hidden inputs appears in the Release |

## 5. Watching, dates and scores

| # | Do | Expect |
|---|---|---|
| 5.1 | Turn watching on, every 60 s; push as `<student2>` | A job from "Push watching" within about a minute |
| 5.2 | As `<student2>`, make a commit with a date before the deadline but push it after; grade with **Last commit pushed before** the deadline | The commit before the push is graded, not the back-dated one |
| 5.3 | Scores page | The pending scores; **Write the pending scores now** writes them |
| 5.4 | Classroom 50's submissions page and its score CSV | Both students' scores, as manual scores; `classroom50` has one `[skip ci]` commit for them and no Actions run |
| 5.5 | Enter a score by hand in Classroom 50 for `<student1>`; grade them again (not forced) and save | The score is reported "kept" and not overwritten |

## 6. Several subjects

| # | Do | Expect |
|---|---|---|
| 6.1 | Repeat 2.1 to 3.1 in `<org2>` with the same classroom and assignment names | Both organizations' jobs and scores are kept apart |
| 6.2 | Put a wrong token for `<org2>` in `.env`; `docker compose up -d` | `<org2>` shows "Token fails"; `<org>` keeps grading and saving |
| 6.3 | `docker compose logs back`, the database (pgAdmin), the API responses | No token appears anywhere |

## 7. Operations

| # | Do | Expect |
|---|---|---|
| 7.1 | Queue a grading of every student and run `scripts/stop.sh --backup` at once | A backup; on `docker compose up -d`, the unfinished jobs run and pending scores are written |
| 7.2 | Change something (watch interval), then `scripts/restore.sh` the backup | The previous state is back |
| 7.3 | Reboot the server | Everything starts on its own and resumes |
| 7.4 | From the previous release: back up, check out the new tag, `docker compose up -d` | The data is kept, the database migrated |
| 7.5 | `scripts/destroy.sh --purge` | Containers, images and data folders gone; Releases and scores in GitHub untouched |

## Record

| Release | Date | Who | Result | Notes |
|---|---|---|---|---|
| | | | | |
