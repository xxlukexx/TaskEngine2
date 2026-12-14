# Task Engine development on Apple silicon

[Development handover](index.md) · [Test evidence](evidence/README.md#native-internal-runs)

Reuse the shared MATLAB R2026a development desktop when available. Check
its paths with `which tePresenter` and `which Screen`. To initialise a fresh
desktop on the development Mac, run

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

Run these nine test files from the checkout root. The 23 tests cover frame
timing, log indexing, file discovery, registry validation, trial construction
and diagnostics, including collection cleanup and keyboard and gaze replay.
The replay tests use PTB key names. No presentation windows are needed.

```matlab
results = runtests({'tests/test_teFrameTiming.m', 'tests/test_teLogIndex.m', ...
    'tests/test_teFindFile.m', 'tests/test_teRegistryValidate.m', ...
    'tests/test_teTrial.m', 'tests/test_teDiagnostics.m', ...
    'tests/test_teCollectionResources.m', 'tests/test_teKeyboardReplay.m', ...
    'tests/test_teGazeReplay.m'});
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

## Checking resource cleanup

Use a fresh R2026a desktop on the same single-panel Mac. Run
`startTaskEngineDev` first. The [window test](../tests/manual_resource_lifecycle.m)
deliberately fails after creating the layers, retries and exercises three
opening cycles with an image, a movie and a sound prepared. It keeps another
PTB window open to expose leaks that closing the last window can hide.
The test checks the laptop's default keyboard queue. Disconnect additional
keyboards before running it.

```matlab
addpath('tests')
manual_resource_lifecycle('composite')
manual_resource_lifecycle('schematic')
```

To check output, run [the synthetic session](../tests/manual_resource_session.m)
on each revision, using a fresh folder each time. Keep the same checkout path,
assets and keyboard configuration. The tracker filename in `measurements.mat`
is absolute. Leave each tracker in place until the comparison is complete.

```matlab
folder = tempname;
manual_resource_session(folder)
% After recording both folders on the same Mac
compare_resource_sessions(beforeFolder, afterFolder)
```

The [comparison](../tests/compare_resource_sessions.m) checks the saved
trial payloads, log order and fields, fixed event times, list fixture, event
registry, timing column order and four frame-state variables. Session clocks,
GUIDs, paths and measured durations vary. The log includes media paths, so the
same path matters. The fixture has three synthetic trials and an empty list.
It exercises neither a full study nor eye-tracker acquisition.

## Checking deferred events

After `startTaskEngineDev`, use the same internal display setup as above.

```matlab
manual_event_flush(tempname)
manual_resource_session(tempname, false)
```

[The fast-save test](../tests/manual_event_flush.m) reloads the serialised
tracker after the first event, an empty repeat flush and a second event.
The second test leaves all seven events pending until `EndSession` and
compares the saved tracker to the presenter's final log. Passing `true`
(the original fixture default) drains the log relay separately first.

With automatic flushing, pending rows are appended after `session_offset`.
Use their timestamps for event timing. Do not assume the last log row is
the end of the session. Compare like modes with `compare_resource_sessions`
because it checks exact row order. The old deferred run lacks seven rows.
See [before and after results](evidence/README.md#deferred-event-checks).

## Checking lab diagnostics

Run [manual_gen2020_diagnostics](../tests/manual_gen2020_diagnostics.m)
after `startTaskEngineDev` on the internal panel. It draws synthetic
33-column samples in real PTB windows. It checks that drawing leaves the
tracker buffer intact and exercises empty results, multiple records,
exceptions and silent playback. It does not check gaze-contingent behaviour.

The Mac runs on 14 December used a shared R2026a desktop in one process.
The logs are under `ptb-native/TEDev1797280401015` in
`Diagnostics1797280531777` and `Regression1797280552274`. All 15 unit tests,
the 120-frame display check, fast saves and the deferred session comparison
with `resourcesFlushAfter1797274033578/deferred` passed. PTB still reported
sync failures. MATLAB Code Analyzer reported no new issues.

Reuse a running development desktop when available. Before running tests,
confirm the active checkout with `which tePresenter` and the current shared
session with `matlab.engine.engineName`. Shut down test presenters before
reloading edited classes. Avoid clearing an operator's workspace.

## Checking mouse sampling

Run [manual_mouse_sampling](../tests/manual_mouse_sampling.m) from the
development desktop with only the laptop panel active. It reads the mouse
without moving it. It brackets each poll with TE timestamps, checks the
first sample, early polls, irregular intervals and a 100 ms gap, then
switches back to the presenter's rate for 12 display updates. Compare the
AOI's timestamps with every row of the gaze buffer. The sample times are
synthetic. Repeating a mouse position across a gap says nothing about
where the cursor was between polls.

The 14 December checks used the same R2026a desktop, process 3159. Logs
are in `ptb-native/TEDev1797280401015` on the Mac.

- `MouseBaseline1797281253544` at `098b39a` returned no initial sample and
  none over 30 fast polls in 136 ms at 60 Hz.
- `MouseQuick1797281339637` returned one initial sample and eight more
  over 30 fast polls in 134 ms.
- `MouseFinal1797281428284` returned eight samples over 30 fast polls in
  141 ms. The complete 60 Hz sequence contained 23 samples, followed by
  22 at the presenter-reported rate. All 45 AOI timestamps matched.
  The 15 unit tests and GEN2020 diagnostics passed. Code Analyzer reported
  no issues in either changed MATLAB file.

## Checking keyboard replay

Use the development desktop with PTB on the path. Run
[manual_keyboard_replay](../tests/manual_keyboard_replay.m) with only the
laptop panel and built-in keyboard active. Keep the keyboard idle. Each run
needs a new directory outside study data.

```matlab
manual_keyboard_replay(tempname)
```

For a scripted trial, prepare the presenter as usual and choose a synthetic
tracker folder. Use the active role exactly as assigned. The initial role
is `default`, even when all three names share one physical device. Here is
an example for an already started session.

```matlab
pres.SwitchKeyboard('participant')
seconds = [0.30; 0.42];
role = ["participant"; "participant"];
key = ["f"; "f"];
down = [true; false];
events = table(seconds, role, key, down);
startTime = pres.StartKeyboardReplay(events);
% Run the trial here. It should poll through KeyUpdate or RefreshDisplay.
pres.StopKeyboardReplay()
```

- [teKeyboardReplay](../teKeyboardReplay.m) expects ordered nonnegative
  seconds, assigned roles, unambiguous PTB key names and logical down flags.
  An optional second input to `StartKeyboardReplay` sets the origin in
  `GetSecs` seconds. For example, use the second output of `RefreshDisplay`
  for a response relative to a flip. A late poll retains the scheduled
  timestamp. Use `teGetSecs(when)` to compare it with TE log times.
- Each poll retains the last press and release per key. Repeated queries
  see the same result until the next update or flush. The any-key time is
  the earliest of those per-key times. The third output is the age of the
  event at query time. `KeyHeld` reads state without consuming transitions.
- `KeyFlush` and role switches clear the previous result and discard
  transitions already due. A held key stays held. Schedule responses after
  the relevant switch and flush, including the flush in `StartSession`.
  `RefreshDisplay('noKeyUpdate')` leaves queued transitions pending.
- Replay ignores live responses except the quit key on the active or
  operator device. The session checks for two quit requests in separate
  polls from the same source, live or scripted. Tasks must still poll
  and honour `ExitTrialNow`. Direct calls to PTB bypass TE replay.
- Playback stays selected after the final transition. Stop explicitly or
  let `EndSession` stop it after the last gaze update. Keep the input table
  with your test files. The saved log marks synthetic onset and offset and
  records the clock origin and event count, without storing the whole script.
- `teEyeTracker_keyboard(pres)` works in functions. Existing no-argument
  scripts can use the workspace presenter. During replay the tracker checks
  Space at each sample even across a long poll gap. Live input can only
  repeat the latest observation across the gap.

### Internal panel results on 14 December 2026

The shared MATLAB R2026a desktop was process 3159 with native PTB 3.0.22.4.
Logs are under `~/codex/ptb-native/TEDev1797280401015` in the folders below.

- `KbBefore1797281678117` at `1c38ac9` and `KbQuery1797281810165` used
  controlled PTB queue results. A 250 ms old press returned about 1.8 billion
  seconds before and 251 ms afterwards. A lone release was missed before
  and had an age of 101 ms afterwards. A press alone no longer counts as
  an any-key release.
- `SpaceBefore1797281843847` and `SpaceAfter1797281905758` used controlled
  Space states. Thirty rapid polls while held and again while released
  returned zero samples in each block before and ten in each afterwards.
- `KbAbort1797282087623` injected queue results at the PTB boundary. The
  presenter ignored a physical response key and needed two physical quit
  events even after one scripted quit. The follow-up run
  `DualLive1797282473885` used the internal operator keyboard and a USB
  participant keyboard. All four taps matched during replay. Two physical
  operator quit presses were needed during participant replay. An extra
  cleanup assertion incorrectly used `KbQueueReserve` for a non-default
  device, which always reports reserved for user code. Direct PsychHID
  checks confirmed both queues had been released.
- `KbFinal1797282105175` passed all 19 unit tests and the native scripted
  session. It checked role filtering, pause, double quit, flush, independent
  releases, held gaze across a gap, AOI timestamps and 16 saved replay
  markers. The ordinary session matched the baseline's 58 log rows under
  the [session comparison](../tests/compare_resource_sessions.m), including
  the event registry, lists, 60 frames, 40 timing columns and four frame
  state fields. The mouse check matched all 44 AOI timestamps. Code Analyzer
  reported no new issues. These checks do not establish physical timing.

## Checking gaze replay

Use [teEyeTracker_replay](../teEyeTracker_replay.m) instead of the live
tracker for synthetic tests. Give the session a separate output directory.
Attach before starting the session. Anchor one trace per trial after the
stimulus flip or another event whose time is known in PTB seconds.

```matlab
tracker = teEyeTracker_replay(60);
pres.EyeTracker = tracker;
% Start the session and prepare the trial as usual.
pres.SwitchKeyboard('participant')
pres.KeyFlush
seconds = [0; .10; .20; .30];
x = [.25; .25; .75; nan];
y = [.5; .5; .5; nan];
samples = table(seconds, x, y);
role = ["participant"; "participant"];
key = ["f"; "f"];
down = [true; false];
seconds = [.20; .28];
events = table(seconds, role, key, down);
[~, flip] = pres.RefreshDisplay;
tracker.StartReplay(samples, flip);
pres.StartKeyboardReplay(events, flip);
% Continue normal display updates. Stop keyboard replay after the response.
```

- Sample times are strictly increasing nonnegative offsets in seconds.
  The nominal sample rate is metadata for tasks. Each row is delivered
  once, on the first eligible poll. A gap adds no rows. Use explicit
  missing samples to end a fixation, as the last AOI hit can otherwise
  persist. Check `tracker.Finished` before starting the next trace.
- Use full-display normalised coordinates. For a saved TE matrix named
  `gaze`, use `seconds = gaze(:,1) - gaze(1,1)` and
  `tracker.StartReplay(table(seconds, gaze), flip)`. Columns 1, 32 and
  33 use the new TE clock. All other measurements, including per-eye
  validity, feed normal storage. Avoid applying window limits twice to
  data that were already transformed. Keep the source recording separate.
- The tracker log records `gaze_replay`. The gaze file identifies the
  tracker as `replay` and records both clock origins and the scheduled
  sample count for each trace in `Notepad.Replay`. Check actual delivered
  rows in `Buffer`. Synthetic sessions skip physical calibration.

Run [manual_gaze_replay](../tests/manual_gaze_replay.m) with
`manual_gaze_replay(tempname)` on the single-panel Mac. On 14 December
the shared R2026a desktop ran two trials each with limits off and on.
All four trials recovered a 150 ms response and the matching gaze sample
after a deliberate 240 ms polling gap. The right target was hit only with
limits enabled. All saved rows, AOI checks, clock origins and markers passed.
See `EtPanel1797282863685` under `~/codex/ptb-native/TEDev1797280401015`.

The follow-up run `EtFast1797282965391` passed with
`pres.SkipSyncTests = true` in 16 seconds for both sessions combined.
The previous PTB setting was restored. Use this option for functional
checks where physical timing is irrelevant. Keep sync tests enabled for
timing and display qualification.

`EtRegression1797282898753` passed all 23 unit tests, keyboard replay,
mouse sampling and GEN2020 diagnostics. Replaying the 52-row keyboard
gaze buffer from `KbFinal1797282105175` preserved columns 2–31 and all
52 samples reached both AOIs, including one created during playback.

**Window limits need a separate investigation.** In `EtNative1797282833415`,
changing `WindowLimitEnabled` mid-session called `ReopenDrawPane`, then
`ReopenWindow` and `CloseWindow`, which rejects an active session. The test
therefore configures limits before opening each session. Check changes in
`foodpref_trial.m` and `vissearch2_block.m` before attributing differences
to gaze handling. The replay work left live trackers and windows unchanged.

## Checking Tobii window coordinates

On 14 December 2026 we ported the GEN2020 lab assignment in
[teEyeTracker_tobii](../teEyeTracker_tobii.m). `StoreNewGaze` already scales
both eyes into the centred drawing window when limits are enabled and
appends the result to the buffer. Returning that same result to
`teEyeTracker.Update` makes live AOIs consistent with AOIs seeded from the
buffer. Do not rescale stored gaze or clamp samples outside the window.

**Mac simulation.** In the shared native R2026a desktop, compare the
driver at `9ee5f79` with the port using the same flat Tobii packets and
fixed clock conversion. Only discovery, SDK data and calibration calls
were simulated and clock measurement was replaced with a known offset.
The production conversion, update, AOI and save paths ran. The private
test folder was `TobiiCompare1797285680405` under the development session.
Keep the fake SDK outside the repository and off the normal MATLAB path.

- `checkTobii.m` used 94,605 synthetic GEN2020 positions mapped back to a
  24-inch 16:9 display from a 33.7 by 27 cm window. Five extra rows covered
  unequal eyes, single-eye loss, off-window gaze and binocular dropout.
  The SDK timestamps, pupil measurements and other auxiliary fields were
  synthetic. Empty polls added no rows.
- `TobCheck1797285728051` and `TobCheck1797285738491` recorded the before
  and after runs. After reopening normal and fast saves with limits off
  and on, all 33 columns of each matching pair were bitwise equal.
  Calibration, Notepad, tracker type and sample rate also agreed.
  With limits off both peripheral membership traces were unchanged. With
  limits on, 2,162 left and 2,156 right sample memberships changed. Both
  traces matched an independent pass over the saved buffer. These counts
  describe samples, not fixations. Saved AOI objects can therefore differ.
- `TobCheck1797285803022` tested active AOIs with current timestamps.
  Centre gaze triggered in both modes. Display x positions 0.28 and 0.72
  triggered the corresponding peripheral targets only with limits on.
  A newly added left AOI agreed with the existing one's membership history.

Before lab rollout, check the physical Tobii display area and calibration
with known centre and peripheral targets, with limits set before each run.
The simulation checks software coordinates. It cannot establish physical
accuracy or predict how a live gaze-contingent session will progress.

## Keeping changes separate

Develop in `TaskEngine2-dev` on branch `dev-v1`. Check the branch and changed files
with `git status -sb` before committing. Record each change and its verification in
the [changelog](../CHANGELOG.md). Keep recordings, session data and local builds
outside the checkout. When publishing development work, target `dev-v1`. Review and validate
changes before merging them into `master`.
