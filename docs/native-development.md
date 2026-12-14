# Task Engine development on Apple silicon

Use a fresh MATLAB R2026a desktop. On the development Mac, run

```matlab
cd(fullfile(getenv('HOME'), 'codex', 'TaskEngine2-dev'))
startTaskEngineDev
```

The launcher prints the checkout and library locations. It selects the development
copy for the current session and leaves the saved MATLAB path alone. Stay out of
other TE checkout folders while running tasks because MATLAB gives the current
folder priority. Quit this MATLAB session to return to your usual setup.

## What the Mac needs

- The `dev-v1` branch in its own directory, with a local copy of the TE
  `assets` folder. Assets are excluded from Git.
- A sibling folder or symlink named `ptb-native`. It contains the
  `Psychtoolbox` runtime and `lsl` with native MEX bindings in `lsl/bin`.
  The tested build uses [PTB 3.0.22.4](https://github.com/Psychtoolbox-3/Psychtoolbox-3/tree/e469f447168b66db95abb879a957a787c6ea85c8)
  compiled from source, liblsl 1.17.7 and a native GStreamer runtime.
  Keep the original build in place because its libraries use local paths.
- `lm_tools` in `~/code/Dev/lm_tools`. If the dependencies live elsewhere,
  supply both directories explicitly with `startTaskEngineDev(buildFolder, toolsFolder)`.
- Input Monitoring permission for MATLAB. On the test Mac both the release-specific
  and plain MATLAB entries were enabled.

The repository contains the launcher and tests. A Git clone alone does not install
the local dependencies or study assets.

## Checking a change

Run the timing unit test without opening presentation windows.

```matlab
results = runtests('tests/test_teFrameTiming.m');
assert(all([results.Passed]))
```

With only the 14.2-inch laptop display active, run the following in a fresh
session after startup. It opens both TE windows, checks keyboard access and
draws a moving image in silent mode. Use a new output folder each time.

```matlab
outputFolder = tempname;
frames = manual_native_te(outputFolder);
```

Inspect `frames.csv`, `check.mat` and MATLAB's warnings. The test checks 120 image
submissions and immediate preview requests. PTB may report synchronization failure
in windowed mode. A pass does not establish physical stimulus timing. For a separate
monitor, see the [preview timing protocol](../tests/preview_timing.md).

## Keeping changes separate

Develop in `TaskEngine2-dev` on branch `dev-v1`. Check the branch and changed files
with `git status -sb` before committing. Record each change and its verification in
the [changelog](../CHANGELOG.md). Keep recordings, session data and local builds
outside the checkout. Push development commits to `dev-v1`. Review and validate
changes before merging them into `master`.
