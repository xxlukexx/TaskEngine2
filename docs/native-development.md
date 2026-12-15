# Task Engine development on Apple silicon

[Development handover](index.md) · [Test evidence](evidence/README.md#native-internal-runs)

For the v1 Metal build follow the [startup and preflight guide](v1-alpha.md).
The two-argument development startup still supports PTB-only tests.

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

The optional [Core Video recorder](presentation-clock.md#optional-core-video-recorder)
goes in `ptb-native/te-timing`. The launcher checks its path if installed.
The development Mac has an ARM64 build. Only explicit timing recordings start
a display link. For quick GEN2020 tests, see the [two speechpic Tab presses
and shortened movie runs](presentation-clock.md#repeating-the-internal-tests).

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
- `Screen` was built using locally extracted GStreamer 1.20.7 headers.
  The native development build now [loads GStreamer 1.28.10](#native-matlab-runtime-on-15-december-2026)
  from Luke's user framework folder. The system framework remains at
  1.20.3. TE prepares fixation sounds even in silent mode.
- The two build scripts and their source trees live in the build folder.
  They assume its local layout. Preserve the working build when testing a
  replacement. Record source revisions, dependency versions and paths.

## Investigating macOS audio hangs

On 15 December 2026 the development Mac ran macOS 26.7.3 with the built-in
speakers. Both stalls reproduced in a standalone GStreamer 1.20.3 process
using one muted fixation WAV. Neither required MATLAB, Psychtoolbox, a
display, concurrent sounds or PsychPortAudio. Muting a TE sound still
runs the hardware audio sink. A successful frame preflight cannot rule
out a later stall in a synchronous native audio call.

| Original stall | Standalone reproduction | Matching blocked threads |
|---|---|---|
| GEN2020 baseline trial 31, `Screen('GetMovieTimeIndex')` | Repeated flushing seeks to zero, cycle 12,301–12,350 | Position query waiting for the ring buffer, audio queue in `AudioOutputUnitStart`, render callback in `AudioUnitRemoveRenderNotify` |
| Shared battery after tracker save, `Screen('CloseMovie')` | Direct transition from playing to NULL on cycle 369 | Main thread in `AudioOutputUnitStop`, render callback in `AudioUnitSetProperty` |

In both cases the CoreAudio thread was inside
`gst_core_audio_remove_render_callback`. Two samples of each standalone
stall showed the same waits. The [upstream fix for GStreamer issue 4155](https://github.com/GStreamer/gstreamer/commit/efb5f4abc572be3fd0566261ff6e43aceb06c57e)
keeps the render callback installed during pause and supplies silence.
Explicit stops between tasks are useful housekeeping. A clean stop in one
run does not establish that this race has gone away.

For comparison, a separate PTB probe completed 1,350 muted GStreamer
starts across six fixation WAVs. PsychPortAudio alone completed 75 opens
and closes with three silent plays each at 44.1 kHz. Standalone pause and
resume completed 3,000 cycles and pause before close completed 1,400.
These are stress tests with deliberately varied delays. Do not estimate
a participant session's failure probability from the cycle counts.

### Repeating the audio stress test

Run [the standalone probe](../tests/te_gstreamer_audio.c) from the checkout
root on a dedicated test Mac. Supply the local assets folder separately.
The example uses the development Mac's extracted headers and installed
runtime. Build outside the checkout.
Run each mode separately. A hang is a possible outcome.

```sh
probe="$(mktemp -d)/te_gstreamer_audio"
D="$HOME/codex/ptb-native/gstheaders"
L="$HOME/Library/Frameworks/GStreamer.framework/Versions/Current/lib"
clang -Wall -Wextra -O2 -I"$D/include/gstreamer-1.0" \
    -I"$D/include/glib-2.0" -I"$D/lib/glib-2.0/include" \
    -L"$L" -Wl,-rpath,"$L" tests/te_gstreamer_audio.c \
    -lgstreamer-1.0 -lgobject-2.0 -lglib-2.0 -o "$probe"
wav="$PWD/assets/fixation/adult/fix_snd_adult_00005.wav"
"$probe" "$wav" seek 20000
"$probe" "$wav" close 2300
```

The probe prints the runtime and a progress line every 50 cycles. If
progress stops for 15 seconds, capture two samples a few seconds apart
from another terminal with `sample PID 1 -file /tmp/te-audio-1.sample`
and a second filename. Confirm the PID belongs to the probe before
terminating it. Check the sink and both thread stacks before classifying
a stall. Verify the actual runtime and plugin paths in any comparison.

The original MATLAB samples are under `~/codex/ptb-native/TEDev1797280401015`
in `TEBase1797290801450/stack.txt` and
`TEBatteryFinal1797296808074/shutdown.sample`. The same parent folder
contains `audio-hangs-1797297590483` with the initial standalone probes
and paired samples for `TEAudioseek1797297876936` and
`TEAudiodirect1797298009016`. The maintained test combines the two
modes and checks state transitions and query results. It completed a
separate 20,000-seek run on 1.20.3, illustrating the intermittent nature
of the failure.

### Private runtime comparison on 15 December 2026

The same test executable completed 20,000 seeks and 1,000 direct closes
on GStreamer 1.28.10. The logs are `TEGst128seek1797298251402.log` and
`TEGst128close1797298315852.log` in the standalone test folder above.
The checksum-verified macOS package was unpacked there as `runtime128`.
Only the probe used its library path, WAV plugin subset and private
registry. Open file checks confirmed the private GStreamer core and
`libgstosxaudio` in both processes. The full plugin scan also reported
a missing Python `gi` module. The WAV tests did not require it.

### Native MATLAB runtime on 15 December 2026

The development Mac now uses the 1.28.10 runtime at
`~/Library/Frameworks/GStreamer.framework`. Its runtime payloads were
extracted to the locations specified by the package under the user
framework directory. No administrator access or shell environment
changes were needed. Other clients linked directly to
`/Library/Frameworks/GStreamer.framework` still use 1.20.3.

The rebuilt `Screen.mexmaca64` and local `ptb-native/build.py` use the
user framework run path. The local PTB source in
`src/PsychSourceGL/Source/Common/Screen/PsychVideoCaptureSupportGStreamer.c`
also opens the user framework's `libgobject` by absolute path. PTB pins that
library across `clear Screen`. Updating the run path alone left both
versions of GLib and GObject loaded. Restart MATLAB after any switch. To verify, play a WAV
and an MP4, then inspect the libraries in the running MATLAB process.
The command-line version alone cannot tell which plugins MATLAB loaded.

```sh
~/Library/Frameworks/GStreamer.framework/Commands/gst-inspect-1.0 osxaudiosink
lsof -p PID | grep -E 'libgstreamer-1.0|libgstosxaudio|libgstisomp4'
```

The original `Screen.mexmaca64`, `build.py` and
`PsychVideoCaptureSupportGStreamer.c` are backed up under
`~/codex/ptb-native/TEDev1797280401015/GSTUpgrade1797298552597`
with checksums and copies of the updated files. To revert this build,
quit MATLAB, check for intervening changes and restore the original
MEX to `ptb-native/Psychtoolbox/PsychBasic`, the build script to
`ptb-native` and the C source to the path above. The earlier system
runtime is still available.

With 1.28.10 loaded, `TEBatteryGST1281797298629996` repeated the full
battery in 242 seconds. All 37 completed trial blocks had the same row
counts, all statuses matched, and the same five tasks failed with the
same errors. The helper also ran. Shutdown returned with zero open windows
and audio devices. This first run preceded the GObject path correction.

After rebuilding, a fresh R2026a desktop cleared and reloaded `Screen`
three times and verified that a muted fixation WAV restarted and advanced
each time. `TEBatteryGSTFinal1797298947179` ran breakimg, gap, video and two
vissearch_ox blocks. It also shut down with zero open windows and audio
devices. All mapped GStreamer framework libraries came from the user
installation. These internal-display checks do not verify audible output,
physical timing or the absence of rare hangs.

## Checking a change

Run these ten test files from the checkout root. The 27 tests cover frame
timing, log indexing, file discovery, registry validation, trial construction
and diagnostics, including collection cleanup and keyboard and gaze replay.
The replay tests use PTB key names. No presentation windows are needed.

```matlab
results = runtests({'tests/test_teFrameTiming.m', 'tests/test_teLogIndex.m', ...
    'tests/test_teFindFile.m', 'tests/test_teRegistryValidate.m', ...
    'tests/test_teTrial.m', 'tests/test_teDiagnostics.m', ...
    'tests/test_teCollectionResources.m', 'tests/test_teKeyboardReplay.m', ...
    'tests/test_teGazeReplay.m', 'tests/test_teAOIFollower.m'});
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

## Following active AOIs

For a test participant that responds to task state, choose this mode before
the first gaze poll. Scripts continue to use the normal presenter, tracker
and AOI methods.

```matlab
tracker = teEyeTracker_replay(120);
tracker.FollowAOIs(.22, .45, .02)
pres.EyeTracker = tracker;
```

[teAOIFollower](../teAOIFollower.m) starts at the centre. It holds the
previous location for the response latency (220 ms here), then looks at
the newest active AOI. With several active AOIs it cycles through the
remaining rectangles in collection order every 450 ms. The final argument
sets the maximum deterministic offset on each axis as a fraction of the
rectangle's size. Zero selects its exact centre. The variation uses sample
indices so it leaves MATLAB's random stream alone. The default settings
are 180 ms, 450 ms and zero offset. With no active target the observer
looks at the centre, including during passive videos. These are test inputs,
not a model of attention or an independent check of where stimuli appeared.

The follower reads AOIs when polled. It can miss an AOI that appears and
disappears entirely between polls. It uses task coordinates, converts back
to full-display coordinates and passes samples through normal storage so
window limits apply once. `Notepad.FollowAOIs` records the parameters.
Use a fixed rate and a new tracker when switching source. This continuous
mode has no end of trace. An initially inactive AOI stays inactive in this
mode and during ordinary tracker registration. GAP registers its
peripheral AOI before presenting that stimulus.

### GEN2020 ET test

Use a private working copy of the lab `tasks` and `batteries/gen2020_et`
directories, with the media and saved registry. The shared task checkout
alone lacks the lab variants and materials. TE can write stimulus caches.
Keep the backup read-only. Add the Mac's `ettools` directory for the
posthoc calibration calculations. Run the tests on the internal panel
from the native development desktop. Use new output directories.

```matlab
manual_gen2020_et(root, tempname, true, true)
folder = tempname;
manual_gen2020_et(root, folder, false, false)
result = check_gen2020_et(folder);
```

The first call tests one GAP and one visual-search trial and exercises
the video skip for each of the three video tasks. The second runs the
entire registered list. The fourth argument selects video skipping.
[The test presenter](../tests/teGen2020Probe.m) uses TE replay to press
Tab at the speech-picture instruction gate and optionally after video
startup. It reports trial onsets in `progress.log` and raises an error if
keyboard polling continues more than 240 seconds into one trial.

[The runner](../tests/manual_gen2020_et.m) retains the saved task lists,
loads the staged lab functions, remaps paths and runs `ExecuteList`. It
uses a synthetic ID, English stimuli, log relay only, muted playback,
skipped sync tests, a fixed seed, the virtual 24-inch 16:9 geometry and
33.7 by 27 cm limits. It skips the participant dialog and initial physical
calibration and stops on errors. The full run includes the lab's scheduled
posthoc points. Those points do not measure physical accuracy with a
synthetic observer. [The checker](../tests/check_gen2020_et.m) reads the
saved session and compares trial order, requested GAP side and visual
search first looks with the raw samples.

### GEN2020 ET on the external display

The [faster stimulus lookup](presentation-clock.md#gap-after-the-stimulus-lookup-fix)
exposes a zero-size interval in the lab GAP pulsing animation. Before using
the full replay below, check the staged GAP copy. The original can raise
GL_INVALID_OPERATION. [GAP version 4](presentation-clock.md#gap-sample-based-srt)
holds the initial width through the first 66 ms. For the staged GEN2020
version with the [corrected online counts](presentation-clock.md#gap-online-validity)
use `CVPixel1797336634121/GapValidity1797357193688/gen2020` under the
Mac working root below. The original lab source and version 4 are preserved.

For the experimental 100 Hz Mac setup, build and load the
[live Metal host and MEX](../tests/metal/README.md#te-integration).
Use the same private lab root and ettools path as above. Check the two
screens and confirm that Core Graphics display 2 is the participant
monitor before running the full battery.

```matlab
folder = tempname;
manual_gen2020_et(root,folder,false,false,100,false,true)
check = check_gen2020_et(folder);
[gap,response] = review_gap_timing(folder);
[summary,frames,events,quality] = teReviewTiming(fullfile(folder,'timing.mat'));
```

The final argument selects live Metal and keeps the lab trial code,
including synchronous refreshes, posthoc points and all media durations.
The external setup uses a 34-inch 3440 × 1440 display with the same
33.7 × 27 cm stimulus area, strict sync checks requested, and an immediate
40% laptop preview capped at 30 Hz. The observer follows active AOIs at
120 Hz. The keyboard simulation starts the speech trials. Playback is
muted but still runs. Use fresh folders. Capture all `PlayStim` calls
in `playback.mat` and keep `timing.mat` with the tracker and gaze files.

The first output of [review_gap_timing](../tests/review_gap_timing.m)
retains the historical summary. The optional second output assumes this
lab GAP version, a synthetic jump to the target and a 24 ms dwell. It
checks the uninterrupted lateral samples, identifies the first poll that
could satisfy dwell and matches playback between the decision marker and
the reward frame. Missing playback logs leave playback timing unknown.
See the [external results](presentation-clock.md#gen2020-gaze-responses-on-metal).

### GEN2020 ET findings on 14 December 2026

On the Mac the working root was `~/codex/ptb-native/TEDev1797280401015`.
The staged lab tree was `GenAOI1797283543623`. The saved lab registry,
181 media files and 16 visual-search AOI files matched the lab backup by
SHA-256. The registry includes emotion trials and three speech pictures
that the standalone spreadsheet does not reproduce. Three trial functions
differ from the shared baseline at `47139a7` after line ending normalisation,
namely GAP, popout and speechpic. This run used the lab copies.

`GenBattery1797283895789/output` contains the full run in native R2026a
with both screens drawn on the internal panel. The saved trial order matched
all 90 planned items. All five videos ran to their natural end, followed by
a warning from StopStim that playback had already stopped. The MATLAB run
completed and the saved files reopened. A Windows console encoding error
only affected echoing the final banner after the run. The verification
log is in `GenVerify1797284704152`.

- At 120 Hz the tracker saved 94,605 synthetic gaze rows and three posthoc
  measurements. The session contained 613 event rows, including 60 each
  for central gaze, peripheral gaze and GAP offset. No trial row had an
  `ev_*` field. Investigate event propagation separately.
- GAP marked all 60 trials valid. The first lateral sample after peripheral
  onset was on the requested side in all 60. Median latency was 224.3 ms
  from the task marker. Median task SRT was 242.2 ms to the reward command.
  Neither measure validates physical display or eye tracker timing.
- Visual search visited five of eight AOIs on every trial. All 16 first
  looks matched the raw matrices. All 16 rows set `no_looks_to_any_item`
  to true despite a look. The branch in `vissearch_ox_trial.m` sets the
  flag when **any** first look exists. Leave historical data unchanged.
- Six popout trials, three emotion videos, 50 faces, dollhouse and three
  speech pictures completed. The speech pictures each lasted about 60 s,
  with nine low and three high beep markers in total.
- In the separate `GenSkipConfirm1797284767031` test, TE logged three
  synthetic Tab deliveries and video durations of 0.423–0.432 seconds,
  yet all three rows stored `skipped = false`. In `video_trial.m` the
  blanking refresh polls the keyboard before the flag is recorded. Check
  the probe's `synthetic_tab` markers when testing skips. Both this issue
  and the visual-search flag belong to the task code. No lab files or
  shared task sources were changed.

The final check in `GenFinal1797284825428` passed 27 tests, reopened the
full session and repeated the five-trial check with recorded Tab deliveries.

### GEN2020 task reporting fixes

The original observations above describe the unmodified lab tasks. The Windows
and Mac TaskEngineTasks working copies based on `47139a7` now set
`no_looks_to_any_item` from the absence of a first look and capture the Tab
response before the blanking flip polls the keyboard. The shared versions are
`vissearch_ox.0002_20261214` and `video.0003_20261214`. The old search version
used text '1' with a numeric format, producing 0049. Video callers keep their
own version labels, so record the shared checkout revision as well. No lab
files, existing data, stimulus timing or field names changed.

On the same Mac, `TaskFix1797285039971` overlaid the four changed files on a
copy of the lab staging tree. `FixSkip1797285050938` recorded three Tab skips
(emotion, 50 faces, dollhouse) with quit false. In `VerifyReports1797285126229`
all 16 first looks and flags matched the raw AOI matrices. Centre-only gaze
gave zero hits, label `none` and a true no-look flag. A 40.840 s emotion video
finished with both flags false. Code Analyzer added no notices. The separate
finite-duration expression in video_trial subtracts current time from onset.
Review it before using duration caps. Changing playback length was outside
this reporting fix.

### GEN2020 gaze and event comparisons

1. **Gaze.** Preserve the existing 33 columns with x/y relative to the drawing
   window. When limits are off the window occupies the display. Feed the same
   coordinates to online AOIs. Before the port, dev-v1 stored adjusted samples
   but returned the original values. Both copies now assign
   `gaze = obj.StoreNewGaze(gaze)`. Verify the SDK display area with physical
   targets before lab rollout. Never rescale an old buffer by default.
2. **Events.** Keep ordered event rows authoritative. The
   [shared trial variable checks](#comparing-shared-trial-variables)
   below cover the subsequent fix and its effect on saved fields.

`GenAuditFinal1797285432073/verifySavedGen.m` and its log compare the saved
synthetic run offline. Invert the centred transform using a 24-inch 16:9
display and a 33.7 by 27 cm window to model full-display input. With limits
off all values passed through unchanged. With limits on the original 94,605
rows were recovered within 1.2e-16, with the other 29 columns unchanged.
Replaying adjusted samples through teAOI matched all 16 search matrices.
Using display coordinates with the same task AOIs changed membership on
1,728 of 3,899 samples and reduced total distinct item visits from 80 to 48.
First looks happened to agree. From GAP peripheral onset to the saved reward
command, the peripheral AOI registered hits on 60/60 adjusted traces and
0/60 display traces. The replay holds the observation interval fixed. It
cannot establish live timeout rates or past participant outcomes.

In `GenEvt1797285374689` the presenter retained the original hstruct. The
lowercase conversion in teReadyForTrial made a new one. SendEvent wrote
`ev_GAP_PS_GAZE` only to the original. Sending twice retained the last
timestamp there. A cell payload created no field. Of 613 saved event rows,
612 matched the 90 trial GUIDs and the other was session SYNC. All 180
GAP timestamps checked against `psonloc`, `csgazeloc` and `troffloc` matched
exactly. The absence of trial fields alone does not imply lost markers.

## Comparing shared trial variables

For ordinary TE trials, ExecuteList normalises the compiled input names
once, then gives the task and CurrentVariables the same hstruct.
Use `[pres, vars, task] = teReadyForTrial(varargin{:})` and pass that handle
through nested tasks. Calling `structFieldsToLowercase(vars)` again makes
a separate object. The shared task checkout removes that second conversion
in GAP, GAP EEG, image, antisaccade, ms and vissearch2. Preserve any lab
differences when applying this small edit. The shared versions are GAP 4,
image 2, antisaccade 3, ms 2 and vissearch2 3.

AddLog still snapshots output fields in lowercase. Do not use names that
differ only by case. Preserve `ev_*` for TE. Each scalar marker field holds
the last timestamp for its label. Repeats and cell payloads are available
in the ordered log relay. A task returning multiple rows must decide which
fields to include in each snapshot. TE does not copy markers between rows.
A new struct returned by a task can omit markers from the shared handle.

### Repeat the comparison

Use a private copy of the [GEN2020 staging tree](#gen2020-et-test) with the
shared foodpref folder added. Both trees should have the same media, battery
and reporting fixes. The test uses the real foodpref function with three
visual search PNGs as test stimuli, limits off and a simulated left response.
[The runner](../tests/manual_trial_variables.m) also calls the five-trial
GEN2020 smoke test, with sync tests disabled and synthetic Tab presses.
[The example trial](../tests/teVariableTrial.m) exercises a discarded nested
return and two output rows. [The probe](../tests/teTrialVariableProbe.m)
schedules the food response. Standalone inputs, ECK conversion and duplicate
names are checked before the session starts.

In the development desktop include the tests and ettools on the path.
For the control use the original GAP and image sources. Place the two
original files tePresenter.m and teReadyForTrial.m from `f8768e9` in
`baseRoot/source` alongside copies of assets, event_relays and zxing.
For the candidate, use the dev checkout and a second copy of those tasks
with the extra conversions removed. The runner prints the resolved paths.
Use new output directories for both runs. The saved files alone suffice
to repeat [the comparison](../tests/compare_trial_variables.m).

```matlab
dev = pwd;
before = tempname;
after = tempname;
cd(fullfile(baseRoot, 'source'))
try
    manual_trial_variables(baseRoot, before)
catch err
    cd(dev)
    rethrow(err)
end
cd(dev)
manual_trial_variables(updatedRoot, after)
result = compare_trial_variables(before, after);
```

### Results on 14 December 2026

The Mac session tree contains `TrialBase1797286318221` and
`TrialTasks1797286530800` as the two task roots. The engine-only run
`TrialEngine1797286481359` recovered foodpref and video markers. GAP and
visual search still returned copies until the separate GAP and image edits.

The final paired outputs were `TrialBaseline1797286802102/output` and
`TrialFinal1797286752853/output`. All nine rows retained their original
fields. The 41 event records had the same labels, order and trial ownership.
All 32 populated marker timestamps matched the corresponding event within
their own run. The control had none. Response, GAP validity, visual search
first look and three video skips agreed. Session IDs, real clock readings,
latencies and gaze durations are run-specific. These are functional checks.

Foodpref now inherits fixation, waitforkeypress, skipped, quit, image_onset,
image_offset and image_duration from image_trial. Its three analysis markers
were present in temporal order. All 27 unit tests passed. Test the remaining
task variants and callers of image_trial individually before rollout.

## Fixation and online gaze

[teFixation](../teFixation.m) returns onset, offset, skipped and reason.
Each call also writes a fixation_log_data row. The reasons are gaze,
manual, skip_all and exit. A fixation skipped before the first frame
has NaN onset and the decision time as offset. Otherwise the offset is
the last fixation flip. The existing GC_FIXATION markers are retained.
To estimate when the image disappeared, inspect the following flip.

[teAOI](../teAOI.m) keeps an initially inactive target inactive when added
to a live or replay tracker. Turning it off closes its active interval.
Turning it back on starts a fresh dwell. Historical samples remain available
for analysis. Online Hit and HasGaze() use only valid gaze from at least
one eye inside the current AOI since activation. Each outside or invalid
sample breaks the run. The elapsed sample time must reach TriggerTolerance
in seconds. Zero accepts one qualifying sample. The tracker must report
dropouts as invalid samples for this check to see them. Explicit historical
time-range queries retain their previous semantics.

The fixation AOI activates after the first fixation flip to prevent sound
setup time from satisfying the 50 ms requirement. GAP sets its peripheral
AOI active at the task's stimulus command. A pre-activation look cannot
satisfy the 24 ms requirement. This can change reward timing, validity
and subsequent behaviour. No stored participant sessions were edited.

## Optional EEG heartbeat

Heartbeats are off by default. For GEN2020, after assigning the EEG relay
and before StartSession, use [teConfigureGEN2020EEG](../teConfigureGEN2020EEG.m).
The development copy of gen2020_main_eeg.m in
`GenEEG1797288106153/batteries/gen2020_eeg` includes this call. This is a
staged script with site-specific dependencies. The lab backup and the shared
installation were left untouched.

```matlab
pres.EventRelays('eeg') = teEventRelay_RobBinary57600(eeg_port);
teConfigureGEN2020EEG(pres)
```

Other batteries can set EEGHeartbeatEnabled, EEGHeartbeatInterval (8 seconds)
and EEGHeartbeatCodes (224 through 239) before starting a session. A relay
must publish LastSuccessfulSend in GetSecs units, update it only after a
successful write and raise errors on failure. The relay must support the
chosen codes. The [GEN2020 relay](../event_relays/teEventRelay_RobBinary57600.m)
sends one byte, waits 1 ms, resets to zero and enforces a minimum 1 ms low
interval before the next byte. Verify physical alignment and write latency on
each device. The shared placeholder HWB driver is unsuitable for this check.

The presenter rejects registered code collisions before starting and checks
ordinary sends for reserved codes. After the idle interval the next completed
flip can send one heartbeat. There is no timer during a period without flips
and no catch-up burst. Normal successful EEG writes restart the interval.
Set `pres.EEGHeartbeatSuppressed = true` around timing-critical blocks and
restore the previous value on exit, including errors. A synchronous write
can delay following work, including a task marker sent just after the flip.

eeg_heartbeat_configuration stores the private RNG sequence, seed and run ID.
eeg_heartbeat records the code, sequence index, host clock readings and write
duration. The optional log relay also receives an EEG_HEARTBEAT_NNN marker.
Exclude these diagnostic events from task analysis. The timestamp estimates
host write completion in TE time. Physical TTL onset remains unmeasured.

### Native checks on 14 December 2026

Run [manual_fixation_heartbeat](../tests/manual_fixation_heartbeat.m) with
a fresh output folder and optionally the staged GEN2020 definitions directory.
It uses a [recording relay](../tests/teRecordingEEGRelay.m), never a physical
port. `FHB21797288250287` loaded 53 event keys and checked the default,
the eight-second interval, suppression, ordinary marker priority, conflict
checks, a missing write confirmation and all four fixation outcomes. The
two gaze intervals were 145 and 130 ms. `SerialHB1797288298129` exercised
the GEN2020 relay with a temporary IOPort stub, including resets, a short
write and the subsequent fault state. Keep the stub off the normal path.

`HBTaskFinal1797288306824` passed all 31 unit tests and the short paired
task comparison with heartbeats disabled. Nine trial rows and 41 event
records agreed on order. All 32 populated marker times matched the event
records. Four new GEN2020 fixation rows had gaze outcomes. One synthetic
GAP trial stayed valid. Its reward latency was 273.7 ms versus 249.6 ms
before the change. One pair of unsynchronised runs cannot establish a
general effect size. The full battery remains a separate test.

## Checking task boundaries

ExecuteList now opens stimuli and logs task_onset when entering a task.
The existing cleanup closes the last task and logs task_offset once.
The previous development version forced a restart on the penultimate
row. The lab edit moved it to the last row. Both reopened the movie and
split a single block of three identical tasks into two logged blocks.

NextTaskWillChange is true before a trial when the next enabled item
in the requested range belongs to another task or there is no next item.
Tasks can use this to stop music on the last trial. A later request to
repeat cannot undo that prediction. Post-hoc calibration waits for a
decision to advance to a different task and still respects the configured
interval. It skips repeats and list ends.

Run [manual_task_boundaries](../tests/manual_task_boundaries.m) with the
staged GEN2020 task root and a new output folder. Use the internal panel
with no other PTB windows open. The fixture prepares real MP4 files,
records calibration calls with a test presenter and reopens the saved
tracker. It skips sync checks and does not measure playback timing.
Pass false as the third argument only to capture an older baseline.

On 14 December 2026, 11 cases covered single and repeated tasks, returns,
disabled rows, an all-disabled list, a partial range and a requested repeat.
All three runs had the same 24 trial rows by task, number, position,
enabled flag, type and target. Each run had 24 unique trial IDs.
Results under `~/codex/ptb-native/TEDev1797280401015` on the Mac follow.

| Run | Movie opens / closes | Task markers | Calibration calls |
| --- | --- | --- | --- |
| Original `BoundaryBefore1797288643373` | 20 / 20 | 40 | 8 |
| Lab one-line edit `BoundaryLab1797288654479` | 20 / 20 | 40 | 8 |
| Revised `BoundaryFix1797288680793` | 16 / 16 | 32 | 6 |

`BoundaryChecked1797288843208` passed with the added trial number and
position checks. `BoundaryRegression1797288770076` passed all 31 unit
tests and the short comparison of nine rows, 41 events and 32 marker
timestamps. Verify music stops as intended in popout and fasterp when
running the full task suite.

## Recovering interrupted trials

With `HandleTrialErrors` enabled, a thrown trial cannot return its result.
ExecuteList now uses the snapshot the task left in `pres.CurrentVariables`.
A task keeping results in a local array must publish them before rethrowing
the error. The lab audgate2 and aud_ss functions do this during cleanup.
Use one row per started sound or train and leave unknown offsets as NaN.
Publish an empty struct array such as `rows([])` if nothing started.
TE then saves only the trial_error entry. It cannot recover unpublished
local values or infer which events belong to a particular sound.

Each recovered row carries `erroridentifier`, `errormessage`, `errorfile`
and `errorline`. The separate trial_error entry retains `errorid` and the
trial GUID. Ordinary errors use the usual trial logger. Failed ECK calls
skip the legacy table conversion. Successful calls retain their own fields.
With error handling off, the original exception goes straight to the caller.

A failed EEG marker still stops execution. TE attempts to flush the partial
rows with `status = 'interrupted_eeg_failure'` before rethrowing the original
error. These rows bypass normal completion and may lack trial timing, task
version and gaze quality fields. Check for an emergency save warning if
the relay or disk fails during the flush.

### Repeat the interruption test

Run [manual_interrupted_trials](../tests/manual_interrupted_trials.m) with
the staged task root and a fresh output directory on the internal panel.
The [fixture](../tests/teInterruptedTrial.m) simulates sound onsets and an
EEG exception. No hardware or sound playback is required. The optional
third argument false captures old behaviour without checking the new cases.

Mac results on 14 December 2026 under `~/codex/ptb-native/TEDev1797280401015`

- `InterruptedBefore1797289054172` lost both sets of sound fields, wrote an
  input row when nothing started and lost the fatal trial.
- `InterruptedLegacy1797289157880` verified 13 rows, six errors and three
  events in both the fast save before EndSession and the final tracker.
  The two snapshots retained distinct sound times and the missing offset.
  The test includes plain and wrapped arrays, a scalar response, an empty
  result, successful controls, ECK calls and the simulated fatal failure.
- `InterruptedRegression1797289175691` passed 31 unit tests and the short
  task comparison of nine rows, 41 events and 32 marker timestamps.
  Standalone checks also passed for missing stack and target details.

## GEN2020 review status

On 14 December 2026 we checked the lab engine against its recorded base
`8cbb267` and the 77 top-level task MATLAB files in the lab task folders
against the shared import `47139a7`. This is a source review. The lab
battery registry and stimuli were staged for testing only. Leave the
backup at `N:\gen2020` unchanged.

**Covered in development.** The presenter now flushes relays before saving,
handles invalid gaze graphics and missing error details, and snapshots
batched results. The Tobii return value and the shared trial handle have
separate tests above. The registry loader, numeric trial numbers and log
helpers already have equivalents in the development tree. Keep the newer
indexed log code. The battery argument to tePackage is present, though
its lm_tools source path still differs from the lab installation.

**Engine work still open**

- Test EEG dispatch order, delivery failures, marker pulses and heartbeat
  timing on the actual GEN2020 adapter. Separately verify other relay types
  and their supported marker codes before enabling heartbeats.

**Task changes deferred to full testing.** These eight files differed in
the original comparison. The shared task commit `39a450e` covers the flag
fixes and redundant variable conversions. It does not import the following
lab-specific changes. Running the lab versions does not validate the
equivalent shared tasks.

| Task | Compare before porting |
|---|---|
| GAP | Explicit trial, gaze, stimulus and reward times alongside event fields |
| Popout | Trial setup and when the background song stops |
| Speechpic | Instructions, beep spacing and markers, 60 versus 30 seconds |
| Resting pond | Timeout direction, paired clean intervals and final offset |
| Face ERP | Very short fixation, face and blank durations |
| Auditory steady state | Started trains, actual offsets, validation and cleanup |
| Auditory gating 2 | Per-sound rows, incomplete trains and cleanup |
| Tactile gating | Pulse and marker timing, row resets and device cleanup |

Other checks include physical Tobii calibration, live AOI dwell on hardware
and the active-session window limit change. The shared video duration cap is
a separate issue from the corrected Tab flag.

## Keeping changes separate

Develop in `TaskEngine2-dev` on branch `dev-v1`. Check the branch and changed files
with `git status -sb` before committing. Record each change and its verification in
the [changelog](../CHANGELOG.md). Keep recordings, session data and local builds
outside the checkout. When publishing development work, target `dev-v1`. Review and validate
changes before merging them into `master`.
