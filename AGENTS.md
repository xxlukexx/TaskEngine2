# Working on Task Engine v1

Read [the development handover](docs/index.md) and the newest entries in the
[changelog](CHANGELOG.md) before editing. The maintained v1 notes live on
`dev-v1` in this repository. Earlier workspace notes are historical evidence.

- Check `git status -sb`, the checkout path, branch and remote. On the development
  Mac the intended checkout is `~/codex/TaskEngine2-dev`. Other copies contain
  distinct experiments and uncommitted work. Leave them intact.
- For native tests follow [the MATLAB guide](docs/native-development.md).
  Check the resolved paths before interpreting results. Keep test outputs,
  recordings, study data, credentials and locally built libraries outside Git.
- For presenter or task changes read the [timing contract](docs/timing-architecture.md)
  and [compatibility plan](docs/task-compatibility.md). Distinguish successful
  rendering from physical timing validation.
- Record code changes and test results in `CHANGELOG.md`. Update the relevant
  guide and the current state in `docs/index.md` when a decision, blocker or
  next step changes. Keep historic measurements tied to the setup that produced them.
  Verify relative links from a clean checkout. Commit and publish only as requested.
