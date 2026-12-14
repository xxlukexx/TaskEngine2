# Task Engine development on Apple silicon

[Development handover](index.md) · [Test evidence](evidence/README.md#native-internal-runs)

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

## Build record

On the development Mac `~/codex/ptb-native` points to `ptb_arm_1797269133043`.
The link selects the local build without changing the system installation.
The old `use_native_te` script in that folder selects `TaskEngine2`. For
`TaskEngine2-dev` use [startTaskEngineDev](../startTaskEngineDev.m).
The launcher checks the locations of TE, PTB, LSL and `isAbsPath`. Confirm
the startup output and use `which tePresenter -all` and `which Screen -all`
if in doubt. Do not save a path containing multiple checkouts.

- The local `build.py` compiled 13 ARM64 MEX modules from the linked PTB
  source with `PSYCH_NOLM` and R2026a headers. The runtime tree excludes
  distributed MEX files. The tested build uses MoltenVK 1.4.2 and libusb
  1.0.30. This is a local source build with a subset of PTB modules.
- `build_lsl.py` compiled 67 [liblsl-Matlab bindings](https://github.com/labstreaminglayer/liblsl-Matlab/tree/76db65cba884bcb365dce8d5ec4803cf4e1dade0)
  against liblsl 1.17.7. TE loads LSL when creating the presenter.
- `Screen` uses locally extracted GStreamer 1.20.7 headers with the Mac's
  existing 1.20.3 runtime. An earlier build lacking media support failed
  while TE prepared fixation sounds, even in silent mode.
- The two build scripts and their source trees live in the build folder.
  They assume its local layout. Preserve the working build when testing a
  replacement. Record source revisions, dependency versions and paths.

## Checking a change

Run these six test files from the checkout root. The 14 tests cover frame
timing, log indexing, file discovery, registry validation, trial construction
and diagnostics. They do not require opening presentation windows.

```matlab
results = runtests({'tests/test_teFrameTiming.m', 'tests/test_teLogIndex.m', ...
    'tests/test_teFindFile.m', 'tests/test_teRegistryValidate.m', ...
    'tests/test_teTrial.m', 'tests/test_teDiagnostics.m'});
assert(all([results.Passed]))
```

With only the 14.2-inch laptop display active, run the following in a fresh
session after startup. The test deliberately passes two registries to check
splash cleanup after an error. It checks successful startup, `SelfTest` and
MATLAB warning state, then shuts down the first presenter. A second presenter
opens both TE windows and checks that repeating shutdown on the old handle
leaves them intact. The test also checks keyboard access and draws a moving
image in silent mode. Use a new output folder each time.
See [manual_native_te](../tests/manual_native_te.m) for the exact assertions.

```matlab
outputFolder = tempname;
frames = manual_native_te(outputFolder);
```

Inspect `frames.csv`, `check.mat` and MATLAB's warnings. The test checks 120 image
submissions and immediate preview requests. It calls `pres.Shutdown` with
ordinary struct log entries, then checks that the presenter is invalid and
`Screen('Windows')` is empty before the fallback cleanup runs. Keep this
order in regression tests. A prior `Screen('CloseAll')` would hide leaks.

PTB may report synchronization failure in windowed mode. A pass does not
establish physical stimulus timing. For a separate monitor, see the [preview timing protocol](../tests/preview_timing.md).

## Keeping changes separate

Develop in `TaskEngine2-dev` on branch `dev-v1`. Check the branch and changed files
with `git status -sb` before committing. Record each change and its verification in
the [changelog](../CHANGELOG.md). Keep recordings, session data and local builds
outside the checkout. When publishing development work, target `dev-v1`. Review and validate
changes before merging them into `master`.
