# Master task timing harness

[manual_master_timing](../tests/manual_master_timing.m) runs a representative
condition per task directory. Use the actual master tree on the development
Mac. The shared source is the study's `_master/tasks` directory. The 193
top-level MATLAB files matched the Mac mirror by SHA-256 for this run.
Some differ from the separate TaskEngineTasks checkout.

## Running it

Start the [native development desktop](native-development.md) with the
development checkout current. Use a dedicated desktop without existing
experiments, PTB windows or sound devices. Run serially. The test presents
flicker and plays attenuated sound. Keep observers away from the stimulus.
The desktop needs the ET tools used by existing tasks.

```matlab
dev = fullfile(getenv('HOME'),'code','Dev');
addpath('tests',fullfile(dev,'ettools'))
root = fullfile(dev,'stim','_master','tasks');
plan = master_timing_plan(root);
disp(plan)
folder = tempname;
report = manual_master_timing(root,folder,120);
```

That command assumes a single laptop screen and deliberately skips sync tests.
For a subset supply e.g. `["vis_ss","gap","video"]` as argument four.
Use an absolute, fresh output directory outside the shared tree each time.
Each task gets its own source and media staging directory, session, tracker,
input, operator and timing files. Allow several GB for staged media. Source
and media stay out of Git. The helper paths for image and video are checked.
Watch `progress.log` for task numbers and `report.csv` for completed results.
A MATLAB exception leaves an error report and partial timing where available.
The response timeout only runs during input checks. A blocked native call
can still require a desktop restart.

### One session for several tasks

[manual_master_battery](../tests/manual_master_battery.m) opens TE once.
This is the preferred way to test task transitions and compare first
use with a repeat. The isolated command above remains useful for startup
tests and for diagnosing a single failure.

```matlab
folder = tempname;
tasks = ["vis_ss" "gap" "video" "speechpic" "vis_ss"];
report = manual_master_battery(root,folder,120,tasks);
disp(report(report.Folder~="",{'Task','Status','Folder','Calls','IconHz'}))
```

Omit the fourth argument to run all mapped entries in inventory order.
A sequence preserves the order and repetitions supplied. Unselected,
excluded and missing entries remain visible. The three optional display
arguments work as in the isolated command. Strict mode runs its scheduled
preflight in the battery windows before starting the session.

The battery keeps one presenter, window pair, replay tracker and TE session.
Each block executes its own list and stages its media between trials. This
leaves loading gaps. It is unsuitable for measuring a continuous stream
across task boundaries. A new copy of the standard event definitions is
used for each block so task-specific codes cannot overwrite each other.
Read the active event definitions from each block's `input.mat`. The
session's final registry reflects only the last block. There is one session
SYNC in the tracker, outside the individual block timing files.

Follow `Folder` in the report to find each occurrence, for example
`001/vis_ss` and `005/vis_ss`. The shared tracker lives under
`synthetic_master`. Each completed block saves its inclusive tracker log
range in `operator.mat`. Reopen a block without counting neighbouring rows.

```matlab
k = find(report.Status=="recorded",1);
run = fullfile(folder,report.Folder(k));
row = review_master_trial(run,report(k,:),120);
[summary,frames,events,quality] = teReviewTiming(fullfile(run,'timing.mat'));
```

Ordinary trial errors are logged with any available timing. Before the next
list, release task-specific stimuli, reset simulated input and clear AOIs.
A failed resource cleanup stops the battery. Do not reuse a damaged graphics
context. The [AOI preview check](../tests/manual_aoi_preview.m) compares
preview pixels with and without the AOI layer. Run it separately as reading
pixels back from the GPU perturbs timing.

### External display

With both displays connected, compare `Screen('Screens')`, PTB screen
resolutions and `teMacRefresh('list')`. Verify the participant display
physically. The presenter uses the highest PTB index and preview screen 0.
PTB indices and Core Graphics IDs use different numbering. The harness
checks that the selected ID is active. The operator must verify the mapping.

```matlab
% Set hz, screen and displayID for the verified participant output first.
subset = ["vis_ss","gap","video","faceerp","fomo","consat"];
pilot = manual_master_timing(root,tempname,hz,subset,screen,displayID,true);
% Inspect the PTB transcript, preflight and pilot before the whole inventory.
fullRun = manual_master_timing(root,tempname,hz,[],screen,displayID,true);
```

Strict mode first opens a clean window for a 300-target
[scheduled check](presentation-clock.md). Inspect `preflight.mat` and
`preflightReview.mat`. A window setup error stops the run. The preflight
does not impose a study threshold. Trials then use ordinary unscheduled
presentation, including preview. Repeat with the intended lab geometry and
rate. The smoke-test fixtures use a nominal 24-inch 16:9 drawing area.
Use the [camera protocol](../tests/preview_timing.md) for physical output.
Only some tasks explicitly request white patches. For the icon task decode
the image state as well as the patch.

## Scope

[Inventory](../tests/master_timing_plan.m) keeps missing and unmapped
folders visible. On 15 December 2026 there were 48 folders. Four were
excluded (`face_ssvep`, `flickererp`, `georgia_pci`, `liveeeg_gan`).
`restingstate` had no source. `oddball` supplied a working chooser only.
Of 42 presentation entries, `geopref` delegates to `video_trial`,
`ph2_mmn` uses its block and `audgate` uses `audgate2_trial`.
Other versions, conditions, full orders and study-specific equipment
still need their own tests.

[Representative inputs](../tests/master_timing_inputs.m) use seeded trials,
AOI-following gaze and [operator replay](../tests/teMasterTimingProbe.m).
Long media receive Tab after loading. Fixations are mostly skipped.
Speechpic polls twice and needs the replayed Tab held across those polls.
Direct PortAudio streams use 0.015 gain. Ordinary TE media use silent mode.
Tactors are offline. Singing receives simulated EEG sync and a log relay.
No physical device timing or full-duration playback is established.

[Legacy inputs](../tests/master_legacy_inputs.m) adapt two scratch copies.
Consat uses its global presenter once, simulates blocking keyboard waits
and runs practice plus one repetition per combination. Its debug printing
remains enabled. ET habituation receives a two-second Space hold through
a [replayed observer queue](../tests/master_look_queue.m). The task reads
`maxduation`. No shared task file is changed.

## Reading the evidence

[Review](../tests/review_master_trial.m) counts tracker rows, events,
movie frame records and animation calls separately. A movie frame record
does not prove a new decoded frame. `LinkedEvents` counts unique exact
same-trial flip timestamp matches across `TimedEvents`. Audio and input
markers may legitimately use other clocks. Inspect `teReviewTiming` for
compositing, main and preview call durations, gaze samples and relay costs.

- `recorded` means the representative session produced data. `review`
  identifies sparse calls, suspicious rows, invalid samples or a specific
  failed check. `failed` can still include an incomplete timing file.
- `Pairs` limits PTB VBL comparisons to adjacent valid animation calls
  with the same owner and no new block. Long and short mean over 1.5 or
  under 0.5 intended intervals. Include first use. Intentional pauses,
  waits and the beeps in speechpic also count. These are review flags.
- `Targets` counts scheduled calls. The original trials all had zero.
  `MissedEstimate` is unknown for them. `ClockGaps` measures gaps in the
  Mac callback stream. Neither statistic establishes optical exposure.
- `IconHz` uses complete onset-to-onset periods. `AfterFirstHz` is a
  secondary comparison that leaves the first period visible in
  `FirstCycleMs`. `CyclesOutside` uses a half-refresh tolerance.

## OBS on the internal panel

On 15 December 2026 the development Mac ran on AC power with the internal
3600 Ã— 2338 display at a nominal 120 Hz. The native PTB build used GStreamer
1.28.10. Each condition ran once, in the order below. OBS 32.0.4 used
macOS display capture with preview enabled, a 1920 Ã— 1080 canvas, 720p30
output and a 6 Mbps recording target. The tests used no microphone. The
previous OBS profile and scene collection were restored afterwards.

| Condition | Animated pairs/s | P99 interval (ms) | Late scheduled flips / 1200 | TE previews skipped / 1200 |
|---|---:|---:|---:|---:|
| Closed | 98.38 | 16.72 | 1 | 65 |
| Preview only | 92.65 | 21.50 | 1 | 317 |
| x264 veryfast | 92.28 | 21.66 | 1 | 756 |
| Apple VT hardware H.264 | 92.48 | 22.16 | 6 | 1129 |

The first two measures pool adjacent animated pairs from the same 41
completed blocks per condition, including intentional waits. The same
five tasks failed in each run. The final two measures come from a
**separate** static `teCheckPresentation` after each battery. The first
target was late in every check. After closing OBS a final check had one
late first target and 71 skipped previews. These windowed checks skipped
sync tests and cannot certify physical timing.

The second Apple VT `vis_ss` trial changed from 15 cycles averaging 67.57 ms
to 19 averaging 100.02 ms (10 Hz). Each cycle still used four calls on
and four off. The median preview call rose from 2.67 to 7.20 ms. Median
compositing stayed near 0.28 ms. There were 30 Core Video callback gaps
in the block. The 30 fps file showed 20 icon onsets in its last two trial
seconds versus 28 for x264. OBS reported no rendering lag during that
block. The video can miss transitions. No trial sustained 7.5 Hz. One
episode cannot establish that hardware encoding caused the change.

For the same order, get `t = master_timing_plan(root)` and set
`a = t.Task(t.Status=="pending")`. Verify 43 entries and use the following
selection. The existing `vis_ss` is the fifth repeat.

```matlab
selection = ["vis_ss"; a(1:11); "vis_ss"; a(12:22); "vis_ss"; ...
    a(23:33); "vis_ss"; a(34:end)];
```

Before the external repeat, identify both displays and explicitly select
the OBS source and participant display. Check refresh rate, sync, capture
framing and preflight again. The internal `panelCheck` helper assumes one
display. Retain the five individual trial rates, since a mean can hide
a sustained change within one trial. Compare recording the operator
display separately if that is the intended site arrangement.

Under `~/codex/ptb-native/TEDev1797280401015` the run folders are
`TEOBSoff1797299387236`,
`TEOBSpreview1797299689859`,
`TEOBSx2641797300020920`,
`TEOBShardware1797300358157` and
`OBSReturn1797300662776` (final static check). The recordings and raw OBS
statistics are in `OBSPanel1797299413384`. The corresponding Windows work
folder contains `panel.html`, the analysis
scripts, CSV files and copies of the movies.

## Shared-session findings on 15 December 2026

The full battery ran all 43 mapped entries in one session in 3 minutes
45 seconds. The chooser had no presentation. Of 42 presentation entries,
34 recorded, three required review and the same five failed as in isolation.
The saved tracker contained one onset and one offset. Its 37 completed
blocks produced 43 trial rows, 349 task events and 13,149 animation calls.
The audit matched the expected trial GUID for every counted event and
animation frame. Row counts and field names matched isolated sessions for
all 37. Behavioural values, optical timing and audio output remain unverified.

The first shared pass exposed deferred markers after task exceptions, an
offline tactor setting leaking into subsequent trial fields and missed
operator Tabs during repeated polling. The harness now drains the log
relay on exceptions and after the session SYNC, scopes the offline port
to its list and preserves each tactile confirmation until it is read.
The timing report also checks for foreign markers and short image phases
in the fleetingfilms debug condition.

After the full tracker save, MATLAB hung in GStreamer closing a CoreAudio
stream. The desktop was restarted and the saved tracker audited in the
fresh desktop. The harness now explicitly stops any shared fixation sounds
still marked as playing between blocks. A subsequent five-block test
including repeated visual search closed all windows and audio devices.
A later [1.28.10 run](native-development.md#native-matlab-runtime-on-15-december-2026)
repeated the full inventory and shut down cleanly. All task statuses,
row counts and the five existing errors matched the earlier run.
Both this stall and an earlier mid-trial hang have since been
[reproduced outside MATLAB](native-development.md#investigating-macos-audio-hangs).

The repeat pilot ran `vis_ss`, `gap`, `video`, `speechpic`, the failing
`popout` and a second `vis_ss` in 32.7 seconds with one session onset and
offset. The icon trials had distinct trial IDs and log ranges. Their first
periods were 157.0 ms and 65.6 ms. One pair on the internal panel cannot
establish the cause of the difference. Retain first-use and repeat results
separately. Session SYNC is excluded from per-block counts.

The tracker could have no AOIs while the cached drawing still covered the
next task. A separate draw-buffer test found 12,012 residual pixels after
clearing. The compositor now omits that layer when no AOIs are active,
including before the next eye tracker update. The same test then found
zero residual pixels and drew a new area correctly. A separate instrumented
GAP to video transition had two areas and 140,864 overlay pixels during
GAP, then zero areas and zero overlay pixels at the first video preview.
These are software readbacks, outside the timing measurements.

## External v1 rehearsal

See the [v1 guide](v1-alpha.md) for the new startup and session evidence.
In rct1 mode the source root now supplies the trial implementation. The
Arbaclofen package supplies trial order and media. Check the version and
digest in the saved tracker. A legacy root can still select a legacy loop.
For one representative entry per task, compare the two saved sessions with
[compare_master_sessions](../tests/compare_master_sessions.m).

## Isolated Mac results on 15 December 2026

Native R2026a, PTB 3.0.22.4, internal panel, 120 Hz reference, preview
enabled, sync tests skipped. All recordings are unqualified. Across 42
presentation entries, 34 recorded, three completed with review flags
and five failed. The 37 completed entries produced 12,396 animation calls.
The results below include separate diagnostic trials on private copies.
They do not establish equivalent data after migration.

| Task | Finding and implication |
|---|---|
| vis_ss | Three 15 Hz icon runs averaged 14.455, 14.687 and 14.635 Hz. First periods were 167.3, 121.8 and 128.4 ms against 66.7 ms. Remaining periods averaged 14.960, 14.962 and 14.941 Hz respectively. All 131 complete cycles had four calls on and four off. Only the outer icon markers carried flip times. Inspect startup and test assigning the actual transition flip to each flicker marker. |
| fomo | Form waits for 14.5 measured intervals before each flip. All 44 pairs exceeded 1.5 intervals by design. Compare against the requested 15-interval period. |
| consat | Counts frames, prints per-frame timing and uses raw keyboard queues. Preserve contrasts and trigger codes when testing scheduling. |
| reading | Review. The second onset assignment overwrites the first. Changing it to offset restored the ordered pair. |
| fleetingfilms | Review. Forced debug mode produced two flips and 16 events with a synthetic choice. Disabling it in a copy produced 608 flips. Review response time units too. |
| vissearch_ox | Review. First look at x8 and a true no-look flag coexisted. The branches assign the flag backwards. Compare raw gaze and existing exports before changing interpretation. |
| ns_pip_local_lang | Failed at logging after playback. Writing the existing lowercase key fixed the collision in a copy. |
| popout | Failed before drawing. Restoring teReadyForTrial allowed the wrapper to run. |
| ph2_mmn | Failed replicating shared variables. A struct snapshot and lowercase numsamples produced three complete tone records with matching markers. A double Tab after the last marker left that row empty because storage follows the skip check. The task also replaces PortAudio times with clock reads. |
| singing | Legacy sync call and empty ECK return. Simulating sync and returning a dummy block number exercised logging with one screen update. Check the EEG clock and define the intended output before porting. |
| vissearch2 | Undefined design. Supplying distractor counts next exposed DrawImageFullscreen. The remaining legacy gaze, time and output calls need a port before timing can be assessed. |
| video and resting_pond | The finite duration or timeout comparison subtracts now from onset. The abbreviated runs do not validate automatic termination. |
| aud_ss, oddball_pond and rocket | Four, three and three gaps in Core Video callbacks respectively. Inspect the raw traces before assigning a cause. |

First repeat the cold pilot on the external monitor with preview. Compare
with preview suppressed and rehearse separately. Retain the first cycles.
For any proposed task change run identical replay inputs and compare row
counts, names, types, valid values, event order, clock origins and skip
behaviour against a reference session using the
[compatibility plan](task-compatibility.md). Keep expected corrections
explicit. The harness makes no changes to the study tasks.
