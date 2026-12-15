# Task Engine v1 timing compatibility plan

[Development handover](index.md) · [Timing architecture](timing-architecture.md)

**14 December 2026 · Static audit of the shared `stim/_master/tasks` tree.**
This audit predates `dev-v1`. The original review used the `timing-mac` copy.
The [replay procedure](presentation-clock.md#repeating-the-internal-tests)
covers selected variants on the native single panel. It does not establish
migration equivalence for a different study list or optical timing.
Source paths below are relative to the audited task tree. Compare SHA-256 hashes
in the inventory before relying on line numbers. Task code remains external.

[Task checks](evidence/task_checks.csv) cover 48 directories. [Source inventory](evidence/source_inventory.csv) covers the 211 MATLAB files copied for review. The inventory counts textual references after excluding full-line comments and function declaration lines. It includes alternate, old and support files. Assignment names are hints only. Dynamic assignments, delegated outputs, resource files, installed battery versions and execution paths still need runtime checks. The empty restingstate directory has no MATLAB files. No task was executed or modified during this review.

Of the 48 folders, 29 contained a direct `RefreshDisplay` reference,
12 called `video_trial`, seven called `image_trial` and seven referenced
`WindowPtr`. These groups overlap. A folder without a direct refresh can
still inherit a pacing change from a shared helper.

## Who uses the returned display time?

**15 December 2026.** All 211 MATLAB source hashes in the current master
task tree matched the inventory. I traced the targets in
[master_timing_plan](../tests/master_timing_plan.m) through their helpers,
including both FOMO drawing functions. The [task table](evidence/refresh_usage.csv)
includes all 48 folders. Four are excluded, restingstate has no MATLAB
source and oddball provides a chooser only. The 42 remaining entries include
tasks that failed during the battery. Counts describe source behaviour,
not successful execution or a specific site's study list.

| Use in the main trial path | Entries | Which times matter |
| --- | ---: | --- |
| Stop decisions based on successive flips | 2 | ms uses elapsed time and saves ball positions. resting_pond adds clean intervals while the operator's flag is on. |
| First frame and blanking flip | 21 | Seven image and 14 movie entries, including the helpers themselves. Preserve onset, offset, duration and markers. vissearch_ox also selects gaze samples from image onset. |
| Phase boundaries | 2 | faceerp and fasterp use the first frame of each phase to time it. Preserve the last drawn frame as the phase offset. |
| Trial boundaries and reversals | 1 | vis_ss controls flicker by frame count and calculates achieved frequency from reversal times. |
| Measurements or diagnostics | 4 | aud_ss and oddball_pond measure deviation from an audio schedule. consat computes frame diagnostics, including immediate debug output. fomo returns first and last times. |
| No use of the returned number in the main loop | 12 | Eleven ignore it and rocket assigns an unused value. Check ordering even here. |

Treat a fixation as a separate phase. [teFixation](../teFixation.m) activates
the AOI after the first confirmed frame, sets the animation clock and sends
registered fixation markers (253 and 254). Its skipped and no-frame paths
have separate timing conventions. The battery normally skips fixation.
Fleetingfilms instruction and practice routines also use image_trial.
The absence of a return value is insufficient to select asynchronous
presentation. For example, rocket sends its target marker after refresh,
antisaccade and ns_cont inspect AOIs, and GAP times decisions and markers
separately from visual feedback. The GAP EEG variant supplies no explicit
display time to its registered state markers.

### What a clock substitution changes

[RefreshDisplay](../tePresenter.m) returns the display time in TE units first
and the local PTB time second. On this Mac, [teGetSecs](../teGetSecs.m)
with an argument converts a recorded time. Without an argument it samples
the clock now. Use the latter for decisions such as a wall-clock watchdog.
Changing the stopping rules in ms or resting_pond requires explicit
equivalence tests. Retain the measured samples even if control logic changes.

The earlier external Metal battery MetalBattery1797342547608 used a log
relay and simulated input. The [matched events](evidence/refresh_matches.csv)
join EventTE to an exactly equal, unique FlipTE within each saved trial.
Across 24 entries there were 53 exact matches, including four rows from
review entries and two from a failed entry. For the 47 matches in entries
marked recorded, median frame submission was 15.78 ms before the reported
display, refresh finish was 0.74 ms after it and event dispatch began
2.05 ms after it. These differences use SubmittedSecs, FinishedSecs and
DispatchSecs minus VBLSecs, respectively. They illustrate possible clock
read locations. They do not measure a rewritten loop or physical EEG timing.

### Which EEG markers use display times?

- faceerp uses fixation, stimulus and blank onsets. fasterp sends its
  saved start and end times after each phase. In the checker trial,
  CHECKER_ONSET, SHRINK_ONSET and BLANK_ONSET were dispatched 511.73,
  321.24 and 301.69 ms after their respective display timestamps.
- In the original master vis_ss, onset codes 101–109 and offset 110 use explicit
  display times. FLICKER_ONSET and FLICKER_OFFSET (111 and 112) omit the
  time argument. In [the 15 Hz trial](evidence/refresh_flicker.csv) all 50
  markers matched the order of transitions between one and zero buffered
  stimuli. Their stamps followed the corresponding flip by a median 0.88 ms
  and a maximum 2.89 ms. This is distinct from the log-only
  [queued implementation](../teMetalFlicker.m), which explicitly
  passes confirmed times for each transition.
- resting_pond uses confirmed condition boundaries and call time for
  changes in clean status. Registered video events in between, ns_50faces,
  resting_sensor and restingvideos2 also carry frame times. Whether an
  image or video label has an EEG code depends on event registration.
- The original reading_trial assigns vars.events.onset twice (lines 6–7).
  READING_EN_OFFSET (91) therefore marked the first frame in the log.
  The last event was the generic VIDEO_OFFSET_reading_en.mp4. Check deployed
  targets before correcting or interpreting data. The stream wrapper sets
  separate keys and reading_ver names video_trial directly.
- aud_ss, audgate2_trial, oddball_pond and ph2_mmn_block use audio start
  times for their train or sound markers. Preserve that independent clock.

[SendRegisteredEvent](../tePresenter.m) defaults to the current time when
no timestamp is supplied. It selects the payload separately for each relay.
The [log](../event_relays/teEventRelay_Log.m) retains the supplied time.
[Enobio](../event_relays/teEventRelay_Enobio.m) and
[NetStation](../event_relays/teEventRelay_Netstation.m) pass converted
timestamps for accepted events. Serial relays such as
[Nijmegen](../event_relays/teEventRelay_BrainVisionNijmegen.m) and
[RobBinary57600](../event_relays/teEventRelay_RobBinary57600.m) write a
code when invoked. A stored time cannot move a physical pulse into the past.
Verify the actual study relay, code range and pulse timing separately.

Use `RefreshDisplay('confirmed')` at boundaries where a decision needs
an observed onset. Ordinary Metal calls now allow one pending frame.
Read the [compatibility results](async-metal.md) before exporting data. Compare
displayed frame IDs, event payloads and times, trigger dispatch, AOI
decisions, saved outputs and trial endings before changing a caller.

## Timing decisions for v1

Keep MATLAB, Psychtoolbox (PTB) and the existing task API for the first migration.
Isolate presentation inside the presenter. The [15 December Metal experiment](presentation-clock.md#metal-inside-task-engine)
tested the synchronous API and a private RCT1 loop replacement separately.
Two of the battery tasks changed event count, so matching row counts alone
cannot qualify a backend.
[Mario Kleiner's direct comparison](https://psychtoolbox.discourse.group/t/experimental-direct-opengl-to-metal-presentation-backend-for-psychtoolbox-on-apple-silicon/5811/11)
found that the newer PTB and direct Metal implementations reached essentially the
same presentation operations. He reproduced failures in standalone Metal apps.
Our [60 Hz replays](evidence/RCT1-60Hz.csv) and [display comparisons](evidence/RCT1-displays.csv)
used PTB 3.0.18. Neither experiment tested the newer backend or established the
cause of the historical RCT1 failures.

Use the [timing architecture decision and evidence](timing-architecture.md)
when choosing a test for each task. The first comparison always uses unchanged task code.

| Timing requirement | Initial test and acceptance question |
|---|---|
| Predetermined sequences such as vis_ss and face_ssvep | Test opt-in scheduling against a fixed refresh reference. Does advance scheduling preserve physical phase, exposure and trigger alignment, including the first cycle? |
| Gaze or response contingent tasks such as gap and ns_cont | Keep the next stimulus responsive to the latest eligible input. Replay samples on both sides of decision thresholds and measure input-to-visible-change latency, validity and reward decisions. |
| Fixed exposures such as faceerp | Check first visible and first blank frames independently. Never skip a required exposure to catch up with the schedule. |
| Audio-led blocks such as ph2_mmn | Measure sound onset, ISI and marker timing while varying preview load. Include intervals with no display updates. |

Keep predicted refresh times separate from flip results. A software warning can
flag a trial for review. A clean software log alone cannot qualify a display.
The [preview test notes](../tests/preview_timing.md) describe what the
camera and software agreed on and where they differed.

## Preserve the public behaviour

1. Keep the existing RefreshDisplay call and both outputs. PTB returns `teGetSecs(vbl)` and local VBL seconds. Metal uses the same two clock domains and may return a future estimate. The timing file separates the task-facing return from confirmed presentation. Preserve FPS, TargetFPS, TargetFrameTime, FlipInterval, noKeyUpdate and gofast behaviour. Record the calibrated interval separately.
2. Keep WindowPtr pointing at the task drawing surface. Include direct PTB primitives, DrawStim textures, backgrounds, patch, alpha, overlays and blank frames in visual comparisons. Do not perform an extra housekeeping flip or call task logic twice to recover from lateness.
3. Keep explicit SendEvent and SendRegisteredEvent times, event payloads, dispatch order, relay destinations and return values. An event may refer to a past frame, an audio onset, an operator key or a gaze decision. Record dispatch separately. Associate a frame only where the source establishes that link.
4. Save diagnostics separately from existing task records. Use session, block, trial GUID where available, presentation sequence and clock domain. Allow multiple output records per trial and events outside trials. Preserve old event counts and field names, including `acutal_fs_sd`. Record both intended and estimated actual times and include the reason when a physical estimate is unavailable.

## Introduce pacing in stages

- Establish the reference from the deployed engine and task combinations. Record resolved source paths, versions, stimulus order, trial arguments, display mode and preview behaviour. Commit `537cd32` changed the development default to `immediate`. Record the actual deployed mode. Use `blocking` for the historical paired-flip comparison. Changing that setting alone cannot recreate the deployed engine.
- Check timing coverage in [tePresenter](../tePresenter.m) before adding pacing. The new timing buffer records while `Animating` is true. Trace the trial and ECK call sites as well as the enclosing block. ph2_mmn runs its actual presentation in the block. Distinguish isolated updates and long intentional waits from continuous presentation.
- Add an explicit mode for continuous frame sequences. Anchor once to a verified display refresh, schedule subsequent targets from that reference, and report lateness against original targets. On a miss, log the missed opportunity and give the task the next feasible target. Only a task that declares a phase policy may advance its stimulus index. Preserve individual legacy draw requests, including blanking and offsets. Keep preview work optional, with measured submission costs and automatic suppression if it consumes the deadline margin.
- For legacy tasks default to compatible behaviour. Make strict qualification available at the battery level so unchanged tasks can be protected. Run the existing task with the new engine before changing task code. Require valid timing for release of time-critical configurations. Preserve the ability to diagnose failures in development.
- Treat audio, video, gaze and input as independently timed sources. A visual refresh can display their state but must not redefine their timestamps. Test event dispatch latency as well as logged event time.

## First targeted reviews

| Source | Evidence and decision |
|---|---|
| `video/video_trial.m` lines 43–85 | The finite duration test subtracts current time from onset. A positive duration cannot normally terminate playback through this branch. Test a long clip with a short limit and ordinary EOF. Version a correction separately because exposure and offsets may change for 12 caller folders. |
| `image/image_trial.m` lines 77–152 | The timeout subtracts one frame from elapsed time. The offset uses a blanking flip. Characterise integer and fractional durations, key termination and skip before adjusting any boundary. |
| `flickererp/flickererp_trial.m` lines 89–120 and `vis_ss/vis_ss_trial.m` lines 86–168 | The former assumes 60 and toggles once per 60/freq calls, with an inclusive loop bound. The latter explicitly doubles the requested frequency for reversals. Verify protocol meaning before sharing code. At 60 Hz with freq equal to 10 the former toggles every six calls and the latter every three. A reversal and a full cycle are different outcomes. |
| `face_ssvep/face_ssvep_trial.m` lines 128–158 | Already indexes left and right stimuli by elapsed time. Compare target-frame lookup with current-time lookup, including contrast phase, before changing it. Preserve its pre-loop marker. |
| `faceerp/faceerp_trial.m` lines 103–125 and `fasterp/fasterp_trial.m` lines 119–138 | The former arms the patch before the flip and the latter after the first flip. Check optical alignment separately. Last drawn and first blank timestamps have different definitions. Preserve both when adding new measurements. |
| `fomo/egidrawform.m` lines 35–72 and `consat/consat_doTrial.m` lines 278–320 | FOMO waits explicitly and sends cycle markers before refreshing. Both draw through WindowPtr. Test for double pacing, waveform changes and altered frame counts. |
| `aud_ss/aud_ss_trial.m` lines 162–185 and `ph2_mmn/ph2_mmn_block.m` lines 115–145 | Preserve audio-clock conversion, per-train records and ISIs. Check block logging, sound onset and marker alignment independently of movies. |
| `gap/gap_trial.m` lines 500–617 and `ms/ms_trial.m` lines 348–390 | Compare gaze-derived validity and SRT, and the separate motion trajectory export. Changing sample density affects raw rows even if the participant trajectory is correct. |

## Evidence required before migration

Run three matched comparisons. First establish repeatability on the deployed version. Then run identical task source on v1. Finally change one task at a time against the unchanged v1 result. Use the same stimuli, random state, trial order and scripted keyboard and gaze traces. Test normal completion, skip, pause, abort, timeout, missing gaze and stalls around phase boundaries. Use a deterministic clock for logic tests and a real display for physical timing.

- Exact comparisons cover output structure, classes, field spelling and units, missing values, record multiplicity, stimulus identifiers, condition order, event codes and destinations, decisions and derived categorical results. Map newly generated identifiers one-to-one and check all relationships. Preserve raw files.
- Compare times relative to the correct reference. Under deterministic replay expect the same decisions and index sequences on an on-time schedule. On hardware set tolerances from the protocol and reference repeatability before testing. Compare individual transitions, duration, phase, jitter, held frames and marker latency. Check trajectories on a common time axis as well as retaining sample counts.
- Run the same downstream import, epoching and scoring on both outputs. Check trial inclusion, reason flags, condition counts, response measures and saved auxiliary tables. Investigate every unexpected difference. Do not use a historical timing defect as the expected scientific result.
- Independently verify intended exposure with camera or photodiode and the appropriate audio or trigger measurement. Repeat with preview on and off, representative load and each supported site setup. A deliberately introduced stall must be detected. Acknowledged behaviour corrections get new task versions and explicit expected differences. Keep unqualified configurations out of timing-critical data collection.
