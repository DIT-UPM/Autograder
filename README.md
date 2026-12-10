# Autograder

The DIT-UPM autograder grades students' programming assignments on your own server, for one or
more GitHub organizations (one per subject), and records the scores in Classroom 50, without
spending GitHub Actions minutes.

This repository holds the deployment stack and the documentation. The code is in:

- [`autograder-back`](https://github.com/DIT-UPM/autograder-back): the API service, the
  student-side engine and the sandbox image;
- [`autograder-front`](https://github.com/DIT-UPM/autograder-front): the web application;
- [`autograder-template-graded-exercise-python`](https://github.com/DIT-UPM/autograder-template-graded-exercise-python):
  the example assignment, and the template every assignment starts from.

Work in progress: the stack and the docs arrive in Phase 6 of the project plan.

## License

[GNU AGPL-3.0-or-later](LICENSE).
