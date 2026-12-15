# Task Engine 1.0 alpha 1

The v1 checkout and companion tasks are the development baseline. The only
Metal setup exercised here uses native Apple silicon MATLAB R2026a and PTB,
the laptop as primary and an external 3440 × 1440 display at 100 Hz. Keep
the machine-specific limits until the next lab machines can be tested.

## Build and run

Use the [native dependencies](native-development.md) and TE assets first.
From the engine root in a fresh native MATLAB desktop, build into a **new**
absolute directory outside the checkout. This builds TE components only.
PTB, GStreamer, LSL and lm_tools are separate dependencies.

```matlab
buildTaskEngine(nativeFolder)
startTaskEngine(ptbBuild, toolsFolder, nativeFolder)
```

Use `startTaskEngineDev` instead for the tests directory. Keep the MEX,
host and refresh clock together. Restart MATLAB if changing builds. The
path checks reject inconsistent binaries. Do not recursively add other
engine copies, the entire study tree or test fixtures to the path.

## Starting a session

Create a new private session folder. Configure the presenter, monitor and
operator preview before opening either window. Run the preflight with
no participant viewing the screen. It exercises a small alternating patch.
The monitor's nominal rate is an input to test against the observed rate.

```matlab
pres.OpenWindow()
result = teStartPresentation(pres,'metal',folder,100,2);
if result.queueWarning || strcmp(result.status,'unqualified')
    error('Inspect the preflight before using queued flicker.')
end
pres.StartTiming(100,fullfile(folder,'timing.mat'),2)
pres.StartSession()
% Run the study lists here. The caller should also arrange shutdown on error.
pres.EndSession()
```

Use `'ptb'` for ordinary PTB with an appropriate refresh rate and display
ID. Calling `OpenWindow` alone retains the PTB default. A failed Metal setup
never switches presentation modes silently. The Metal window requires the
laptop as primary and PTB screen 1 as the participant panel. Confirm the
panel identity in person and with `teMacRefresh('list')`. The native display
ID and resolution are specific to this device.

The preflight saves the raw timing MAT file and `preflightReview.mat`. The
Metal preflight uses confirmed drawable times for ordinary and queued
cadence. It also records predicted and wrong-refresh counts, and the
confirmed onsets of the 10 Hz patch. A median of 100 Hz can coexist
with long holds. Check the actual intervals in representative tasks.
A successful queue check does not certify the display or the EEG system.
The example above rejects a failed queue check. Choose stricter acceptance
criteria for the study before enrolling participants.

## One frame ahead on Metal

Rebuild the MEX and host together. Once Metal is selected, ordinary
`RefreshDisplay` uses PTB drawing and allows one presentation to remain
unconfirmed at return. The presenter collects the previous result and
prefetches the next drawable. Both numeric outputs may refer to a future
refresh. Keep the previous synchronous behaviour for a whole session by
setting `pres.MetalAsync = false` before opening. For a single boundary
use `pres.RefreshDisplay('confirmed')`. This also works on the PTB path.

The predictor uses the last ten Core Video intervals, the previous
confirmed onset and a one-refresh minimum lead from Metal submission
on this Mac. It waits instead if the clock is stale or unavailable.
A delayed drawable can miss its predicted refresh. A task that reads
the current CPU time immediately after return can see a negative elapsed
time. Use the same clock for both endpoints of an animation.

In the timing MAT file `ReturnedTE` preserves the numeric value supplied
to the task. `PredictionSecs` is the corresponding local estimate when
one was used. `MetalFrameID` links these calls to one-based native rows.
Zero denotes a different submission path. `VBLSecs`, `StimSecs` and
`FlipTE` use confirmation. `PredictionErrorMs` is positive when Metal
reported a later onset. The tracker, movie log and values calculated by
the calling task retain their original numbers. Exact event links use
the returned value and trial identity. Review timing with
[reviewMetalPredictions](../tests/metal/reviewMetalPredictions.m) after
closing the window. It checks frame identity and reports effective rates
including within-animation holds, separately from queued playback.

Buffered events still wait for the current drawable. Legacy events given
the outstanding return value also wait when a non-log relay is installed.
Other immediate calls have no inferred frame association. The EEG
heartbeat and native serial paths retain confirmed returns. Keep using
buffered markers for triggers that must follow a particular image.

## Writing tasks

- Use a normal `RefreshDisplay` when gaze, video, audio or keyboard input
  can affect the following draw. Do not assume each call advances by one
  refresh. Use elapsed time for motion when the design specifies a speed.
- Request `pres.SendEvent(10,'on_next_refresh')` before the target refresh.
  For a registered marker use `SendRegisteredEvent` with the same argument.
  Cancel pending markers with `CancelFrameEvents` if the draw is abandoned.
  The queuing call returns NaN. A receipt time at the EEG amplifier remains unmeasured.
- For predetermined displays use [PlaySequence](../tests/metal/README.md#playing-a-sequence-in-a-task).
  Capture up to eight different static TE composites. Repeat indices to
  hold them. Attach markers to the sequence boundaries. Keep heartbeat off
  during playback. An interruption aborts playback and requires closing
  and reopening the Metal session. Do not handle it as a completed trial.
- The companion `vis_ss` version 4 selects the queue on Metal. It retains
  the original synchronous loop on PTB. Its icon cycles must be whole
  cycles. It rounds each edge from the trial origin, allowing a late frame
  to shorten a hold. A missing transition or mismatched patch fails the
  trial. Keep all legacy output names, including `acutal_fs_sd`. These
  historical values summarise reciprocal reversal intervals. Use the
  measured onset-to-onset rate in the timing report to evaluate VSSR.

## What is saved

When timing is enabled, `StopTiming` saves the raw recording first and
writes a neighbouring `*_summary.csv`. `teTimingReport(file)` regenerates
the table. For each owner the report shows the reciprocal median interval,
long intervals, sustained slow and half-rate runs, and available flicker
metrics. Only consecutive animation calls from the same owner and block
are eligible. Ten or more consecutive gaps above 1.5 refresh periods
trigger the slow flag. The half-rate flag requires ten within 1.75–2.25
periods. Deliberate holds and frame-limited content can trigger a flag.
An unscheduled call has no missed-deadline estimate.

On linked `vis_ss` trials the onset count and estimated frequency use the
change from blank to buffered icon between the trial's two outer markers.
The report flags a deviation above 2% or an incomplete measured cycle.
Absent estimates require investigation. Neither that screening limit nor the
95th percentile phase error constitutes a study acceptance criterion.
Core Video ticks, presentation confirmations and optical changes are
different observations. Preserve raw timing and camera evidence separately.

The existing log row `taskversion` is retained. Reopen the tracker and
inspect `tracker.Software` for the runtime, backend, engine sources, event
relays and available native modules, including the Metal host. Each task
record carries the declared version, folder, resolved entry point and SHA-256
digests of the top-level MATLAB files on first use. The record's
`trialGUIDs` join to `trialguid` in the log. A multi-tone block can have
several rows per GUID. Shared image and movie helper paths describe what
was available. They do not prove a function was called. A resumed session
preserves earlier software under `previous` if it exists.

Do not edit code, change paths or replace binaries during collection.
A digest identifies on-disk bytes, including line endings. It cannot
reconstruct code, identify in-memory edits or establish which media and
lists were used. Archive both repositories, study overrides, lists and
materials separately. The earlier RCT rehearsal recorded only the first
GUID per registration. The later master and GEN2020 runs use full GUID lists.

## Rehearsals

Use `startTaskEngineDev` and the [master harness](master-timing.md).
Prepare private task folders combining the companion MATLAB files with
the matching study materials. Keep the registry and battery order intact.
Never point a staging write at shared stimulus or participant folders.
The RCT mode needs the Arbaclofen list and package alongside the master
tree. It loads the stimulus order from the package and uses the supplied
task source. GEN2020 keeps its lab-specific wrappers, image and GAP fields.

On the Mac the following command prepares a new master test tree. Use the
printed path as `root`. Material links still resolve to the original files,
so only use the staged tree with the harness that copies inputs privately.

```sh
python3 tests/stage_master_source.py "$HOME/codex/TaskEngineTasks/tasks" \
    "$HOME/code/Dev/stim/_master/tasks" "$HOME/alpha-test-inputs"
```

```matlab
manual_master_timing(root,masterRun,100,[],1,2,true,'metal');
manual_master_timing(root,rctRun,100,[],1,2,true,'rct1');
addpath(fullfile(fileparts(which('tePresenter')),'tests','metal'))
trials = reviewRCTVSSR(rctRun);
manual_gen2020_et(lab,genRun,false,false,100,false,true);
check_gen2020_et(genRun)
check_session_software(genRun)
```

Use `compare_master_sessions` for single-entry master batteries and
`compare_timing_sessions` for identical compiled lists. Inspect raw fields,
types, ownership and event values. Object payloads can differ even with
matching stimulus names. A completed rehearsal verifies execution only.


## 15 December 2026 results on the M1 Pro

Tests used a laptop preview capped at 30 Hz and the external 100 Hz screen.
The operator and gaze used replay. No live EEG amplifier, photodiode,
microphone or eye tracker was connected to the test harness.

- **Preflight.** Both the master and GEN2020 runs measured 49.99 direct
  calls/s, 99.98 queued confirmations/s and 9.998 Hz for the 10 Hz patch,
  without a missing edge. The direct rate made the overall result review.
- **RCT1.** The 23 scheduled task entries produced 281 rows. The rehearsal
  included all 216 FaceERP and 54 VSSR trials, short resting and auditory
  fixtures, and skipped fixations. All 6,411 marker payloads, their order
  and trial ownership matched the previous queued run. No columns were
  removed or retyped. The three auditory steady-state rows gained
  actual_offset, condition, eeg_code, frequency_hz and skipped.
- **Master.** [All 42 presentation entries](evidence/alpha-master.csv)
  recorded 50 rows. All 50 mapped to a task registration after reopening
  the tracker. Oddball was a chooser only and restingstate was empty.
  Four archived tasks were excluded. Among the 37 entries with a completed
  comparison run, 32 matched exact event payloads and ownership, 25 matched
  field names and classes, and 23 matched both. Neither row count nor
  matching schema establishes behavioural equivalence.

[Queued RCT1 confirmations](evidence/alpha-rct-vssr.csv) included every
expected icon onset, patch rise and registered flicker transition. The
queue recovered phase after occasional long intervals. From first icon
to final blank, 195 intervals exceeded 15 ms. The largest
onset phase excursion was 23.46 ms.

| Target | Trials | Confirmed icon onsets | Mean onset rate | Largest absolute phase error |
|---|---:|---:|---:|---:|
| 6 Hz | 18 | 540 | 6.003 Hz | 23.46 ms |
| 10 Hz | 18 | 900 | 9.997 Hz | 10.90 ms |
| 15 Hz | 18 | 1,350 | 15.007 Hz | 17.54 ms |

### Interpreting the master differences

- In three seconds the updated vis_ss produced 45 queued cycles where the
  earlier synchronous run produced 25. Reading now has the correct English
  marker pair and an onset column in place of the generic video offset.
- Breakimg and foodpref retained the event names, order and image names.
  Their payloads include stimulus objects, which differ across runs.
  Foodpref also logs a measured response time.
- In ms, each update advances by a fixed distance calculated from nominal
  FPS. The original and current workbooks contain 128 and 137 nonzero
  position rows respectively, followed by a zero row in each. A second
  horizontal bounce at update 134 explains the extra event in the new run.
  The approximate horizontal speeds computed from the logged positions
  and 2.5 cm ball width were 7.14 and 7.59 cm/s. The intended per-axis
  value is 17.5 cm/s. Bounce events are dispatched at the end of the trial.
  Decide whether to retain the legacy trajectory or version a time-based
  trajectory with new trigger handling. Do not pool these as equivalent.
- Other schema changes include event times from shared trial variables,
  returned nested image results, auditory labels, sample-based GAP SRT,
  explicit seconds for Fleeting Films and a populated oddball_pond label.
  The early RCT1 run predates that label. The master run predates the two
  later corrections to between and resting_pond labels.
- The five previously failing tasks have no complete baseline to compare.
  Singing recorded 180, 181 and 182 in sequence with simulated sync.
  The new vissearch2 trial logged eight visual events and one correct
  simulated look, with a 248 ms SRT. Its AOI, speed and scoring conventions
  need study review. The original ECK block generator was outside the test.


### GEN2020 gaze and data checks

The complete lab list ran without skips. Its 90 rows and 613 events
matched the reference order and trial ownership, with no removed or
retyped fields. Only GAP added fields, psfliptime, psentrytime and
srtsample. All 90 rows mapped back to the saved software records and
the engine digests matched the source tree. There were 90,222 simulated
120 Hz samples, 60/60 valid GAP responses to the expected side, and
16/16 search first looks agreed with saved gaze. No first-look flags
contradicted those observations.

[Latency summary](evidence/alpha-gap.csv) gives medians, 95th percentiles
and maxima. Median command SRT was 288.2 ms. Median sample SRT was
198.7 ms, from the first confirmed peripheral frame to the qualifying
sample. Reward presentation followed the sample by 91.0 ms including
25 ms dwell, or 66.0 ms from eligibility. This measures a simulated
response, excluding tracker hardware and optical delay. All 90 trials
contained at least one stretch of ten two-refresh intervals. Nothing
here demonstrates a 100 Hz gaze-contingent loop.

### External OBS and camera check

[Six paired trials](evidence/alpha-obs-optical.csv) used the same v4 task
and build with OBS closed, then with OBS recording the external monitor.
The capture input was 3440 × 1440. The recorded Apple VT H.264 stream was
1280 × 720 at 30 fps. OBS was closed and the original profile restored.
Both runs had 310 confirmed rises. Counting intervals longer than 15 ms
from first to last rise per trial gave four without OBS and 20 during
recording. One ordered pair cannot establish causality.

For the OBS run the Pixel 9 Pro reported 240 fps. We divided its slow-motion
packet timestamps by eight. Centre icon and corner patch bands each yielded
310 rises. The icon counts were stable at four rising thresholds from
45% to 64% with 40% rearm. Patch thresholds 100 and 135 agreed. At 175
two rises were missed. Measured icon frequencies were 6.003–6.006,
9.997–9.999 and 15.011–15.012 Hz. The largest absolute phase departure
was 16.2 ms. After removing a constant offset per trial, the worst trial's
95th percentile absolute timing difference between phone and Metal was
9.4 ms. This comparison says nothing about the absolute offset of the
phone clock. Use an optical check when changing hardware or display mode.

The log relay's rising-edge stamps matched the recorded presentations.
MATLAB dispatched them later, with a longest delay of 45.9 ms in this run.
For devices without timestamp support use the dedicated native serial path
and measure delivery on the physical system. Pseudoterminals matched all
expected bytes for Nijmegen, Ghent and RobBinary57600 including the
deliberate 160 ms MATLAB stall. The 21 measured scheduled write starts
ranged from 0.41 to 4.09 ms after confirmation. This excludes cable,
adapter and amplifier delays.

### Reproducing and qualifying the setup

On this development Mac locate `TE1Alpha1797357952689` inside
`~/codex/ptb-native/TEDev1797280401015/CVPixel1797336634121`.
Use the following private run folders to find raw logs and inputs.

| Check | Folder |
|---|---|
| RCT1 | AlphaRCT1797358261426 |
| Master | AlphaMaster1797359103374 |
| GEN2020 | AlphaGen1797359414899 |
| Same task, OBS closed | AlphaOff1797360205502 |
| OBS and optical recording | AlphaOpt1797360273105 |
| Serial loopback | Serial1797360384888 |
| Corrected labels | AlphaFinalLabels1797360470853 |

The earlier RCT1 run used the same native source before the final startup
and reporting changes. All 281 rows were matched using saved log ranges,
first trial GUIDs and exact staged source digests. The 23-block rehearsal
was compared with SeqAll1797352760521. Master used MetalBattery1797342547608
as reference and GEN2020 used GenMetal1797353904705.

For the next machines, verify physical display identity before adapting the
native constraints. Repeat preflight, the optical run and all three batteries.
Check operator controls, live gaze coordinates, actual sound onset and EEG
marker arrival with the acquisition rig. Agree thresholds before deploying.
