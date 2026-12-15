# Task Engine v1 development handover

**15 December 2026 · Development branch `dev-v1` · 1.0-alpha.1 · One external setup tested**

This branch is the authoritative home of the v1 design, validation results and
next steps. The [changelog](../CHANGELOG.md) records what changed. Use the [v1 startup, timing and tracking guide](v1-alpha.md)
for new batteries. Keep historical setups separate from the current build.
The companion tasks now target v1. Hardware qualification is outstanding.

## Start here

1. On the development Mac, use `~/codex/TaskEngine2-dev`. Run `git status -sb`,
   `git log -3 --oneline` and `git remote -v`. Check the remote is
   `xxlukexx/TaskEngine2` and the current branch is `dev-v1`. Compare with
   `origin/dev-v1` after fetching if you need the published state.
2. Use [native MATLAB setup and checks](native-development.md) for R2026a.
   Reuse the running development desktop. For a fresh desktop, run
   `startTaskEngineDev` once. The earlier
   `use_native_te` launcher selects the original checkout.
3. Pick the relevant guide below. Check [the evidence register](evidence/README.md)
   before quoting a rate or comparing configurations.

| Question | Maintained guide |
|---|---|
| Why keep MATLAB and PTB? What should timing guarantee? | [Architecture and clock comparisons](timing-architecture.md) |
| How do we schedule flips and inspect timing files? | [Presentation clock and preflight](presentation-clock.md) |
| How do we protect existing studies and data? | [Task migration plan and audit](task-compatibility.md) |
| Which tasks need a confirmed flip time? | [Battery callers and EEG markers](task-compatibility.md#who-uses-the-returned-display-time) |
| How do we measure rendering and preview costs? | [Preview and camera protocol](../tests/preview_timing.md) |
| What did the native build use? | [Dependencies, startup and tests](native-development.md) |
| Which audio checks already exist? | [Sound playback](sound-playback.md) |
| Where is the earlier analysis documentation? | [Analysis database](teAnalysisDatabase.md) |

## External timing on the M1 Pro

The [Pixel recordings](presentation-clock.md#external-monitor-on-15-december-2026)
showed about 30 new images/s at 60 Hz and 50 at 100 Hz. The original
Arbaclofen `vis_ss` task produced about 7.5, 5 and 3 Hz for 15, 10 and 6 Hz
at 60 Hz. Core Video kept a regular refresh cadence throughout. Use the
PTB flip intervals and actual task cycle lengths to detect this failure.
Zero target violations on an unscheduled trial tells us nothing about its rate.

The [opt-in Metal path](../tests/metal/README.md#te-integration) now accepts
TE composites. [PlaySequence](../tests/metal/README.md#playing-a-sequence-in-a-task)
can present prepared images and [buffer events](../tests/metal/README.md#markers-on-the-next-refresh)
against confirmed frames. The [RCT1 comparison](presentation-clock.md#queued-vssr-and-buffered-events)
found near-target optical rates for 6, 10 and 15 Hz with queued VSSR.
The [one-frame-ahead comparison](async-metal.md) covers the new Metal
default and the synchronous reference. Ordinary Metal calls can now return
a predicted onset. PTB remains the startup default. Physical EEG alignment
and other display configurations remain untested.

The [live Metal buffer](../tests/metal/README.md#long-metal-sessions)
now grows in blocks of two million frames. Rebuild the MEX files and host
together. Inspect `host.log` for any growth during a long recording.

[FaceERP 5](faceerp.md) queues the three static phases on Metal. All 648
phase stamps in the rehearsal matched their drawable times. Compare
exposures across versions using the first stimulus and first blank.

## Timing work on the internal panel

Use [one shared session](master-timing.md#one-session-for-several-tasks)
for ordered tasks and repeats. Keep the isolated harness for cold starts.
The preview compositor now suppresses stale AOI drawings when the collection
is empty. See [the shared-session audit and shutdown caveat](master-timing.md#shared-session-findings-on-15-december-2026).
Both [macOS audio hangs](native-development.md#investigating-macos-audio-hangs)
reproduced with a single muted WAV in GStreamer 1.20.3 alone. The Mac's
[native PTB build now uses 1.28.10](native-development.md#native-matlab-runtime-on-15-december-2026).
The full battery completed shutdown with the same task statuses and row
counts. Test both cold and repeat trials on the external participant screen.

The [internal OBS comparison](master-timing.md#obs-on-the-internal-panel)
caught a sustained 10 Hz segment in one 15 Hz icon trial during Apple
hardware recording. Repeat with the external display before choosing a
recording setup. Preserve both OBS and TE logs.

The [presentation clock, preview budget and preflight](presentation-clock.md)
are opt-in. [Internal replay results](presentation-clock.md#internal-results-on-1415-december-2026)
cover 38 unit tests, two full GEN2020 sessions, the shorter comparison tasks,
deliberate stalls and repeated flicker. All 90 full-session trial schemas
and 613 event payloads matched. The first icon cycle needs attention.
Retain the initial run and test task rehearsal
separately. The external display remains unqualified.

## Current priorities for input replay and GEN2020

**GAP online counts.** The [external GEN2020 run](presentation-clock.md#gen2020-gaze-responses-on-metal)
completed all 90 trials. The old opposite-side exclusion rejected 36 of
60 correct simulated shifts. [GAP version 5](presentation-clock.md#gap-online-validity)
corrects this in the master and staged GEN2020 tasks. Offline validity
is calculated separately. The
[stimulus lookup fix](presentation-clock.md#gap-after-the-stimulus-lookup-fix)
removed a 210 ms stall after starting playback. [GAP version 4](presentation-clock.md#gap-sample-based-srt)
guards the first 66 ms of the pulsing reward and records a second SRT.

**Tobii gaze port tested on 14 December 2026.** The
[stored gaze and AOI checks](native-development.md#checking-tobii-window-coordinates)
passed with simulated input. Check the physical display area before lab
rollout. The [trial variable comparison](native-development.md#comparing-shared-trial-variables)
covers `CurrentVariables` and the restored `ev_*` fields.

Steps 1–5 have passed their targeted checks. Keep the remaining task
runs for full testing. See [GEN2020 review status](native-development.md#gen2020-review-status)
for outstanding engine decisions and the eight lab task differences.
Reuse the Mac's shared MATLAB R2026a desktop when available. Check the active
session and paths before use. A native media call hung
in one baseline replay and the desktop was restarted.

1. **Mouse gaze sampling fixed.** [Native tests](native-development.md#checking-mouse-sampling)
   cover the first sample, fast and irregular polling, gaps, rate changes
   and agreement between the gaze buffer and AOI timestamps.
2. **Keyboard refactor and timed replay complete.** See the
   [replay example and checks](native-development.md#checking-keyboard-replay).
   `teKeyboardReplay` supplies key transitions and held state to the
   presenter. `teEyeTracker_keyboard` now supports replayed Space holds.
   The follow-up [two-keyboard check](native-development.md#checking-keyboard-replay)
   passed with a real operator quit during participant replay.
3. **Gaze and keyboard replay working together.** See the
   [example and native checks](native-development.md#checking-gaze-replay).
   Use a common flip origin. Set window limits before opening the session.
   Changing them mid-session currently fails when TE tries to reopen a
   window. Check this before interpreting results from tasks that switch
   limits, especially foodpref and vissearch2. Motion or contrast driven
   gaze remains optional.
4. **AOI following and full GEN2020 ET run complete.** The
   [runner and results](native-development.md#following-active-aois)
   cover all 90 lab trials and a separate video-skip test. All 60 GAP
   trials were valid. The [two reporting fixes](native-development.md#gen2020-task-reporting-fixes)
   passed a separate test in the shared TaskEngineTasks working copies.
   Keep the original lab staging tree and results as the baseline.
5. **Shared trial variables passed the short comparison.** Nine output
   rows and 41 events agreed on order. All 32 marker timestamps matched.
   At full testing include image callers, GAP EEG, antisaccade, ms and
   vissearch2. Use TaskEngineTasks at `39a450e` for these changes. Do not
   use the unmodified lab copies to assess the final GAP or image behaviour.
   The [fixation and online gaze changes](native-development.md#fixation-and-online-gaze)
   passed the short harness. Check gaze timing on physical hardware.
   The [EEG heartbeat](native-development.md#optional-eeg-heartbeat) is opt-in.
   GEN2020 uses it in the staged developer script. Verify on the lab device.
   [Task boundaries](native-development.md#checking-task-boundaries)
   passed 11 cases. Check music at list end during full task testing.
   [Interrupted trials](native-development.md#recovering-interrupted-trials)
   passed synthetic recovery tests. Check the physical EEG adapter and
   both auditory tasks with their lab-specific cleanup code before deployment.
   Leave the lab backup at `N:\gen2020` unchanged.

## What has run

- **Historical external tests.** On one M1 Pro with R2021a and PTB 3.0.18,
  the camera detected both slow and fast visual stimulation. The preview can
  affect pacing. The cause of the reported RCT1 site failures remains unknown.
  The run labelled `Native` used the laptop at 120 Hz on this older stack.
- **Development checkout.** The branch started at `3de5e1f`. Commit `537cd32`
  added frame logging, preview modes and tests. `eaee6e6` added native startup.
  `8767aad` fixed shutdown on struct logs. The general preview default is now
  `immediate`. The historical paired flip mode is `blocking`.
- **Native internal test.** R2026a and self-built ARM64 PTB 3.0.22.4 ran TE,
  read the keyboard, logged 120 image frames and 120 preview requests and
  shut down successfully. The [startup and shutdown checks](native-development.md#checking-a-change)
  and all 15 unit tests passed. PTB reported sync failures on both windows.
  That initial test was internal only. See the [later external check](#external-timing-on-the-m1-pro).
- **Resource checks.** Both preview modes passed repeated window setup and
  shutdown with other PTB resources open. See the [synthetic session checks](native-development.md#checking-resource-cleanup)
  before changing data handling.
- **Event persistence.** The GEN2020 flush ordering fix recovered seven
  pending rows in the [deferred session test](evidence/README.md#deferred-event-checks).
  A saved log can include events after `session_offset`. Use the event
  timestamps. Historical files have not been repaired.

- **Shared task source.** The companion `TaskEngineTasks` repository starts
  at `47139a7` on `main`. Copies are in `~/codex/TaskEngineTasks` on the Mac
  and `TaskEngineTasks` in the Windows workspace. The timing comparison used `17aa17f`.
  All 211 MATLAB files at import matched the [inventory](evidence/source_inventory.csv).
  Commit `39a450e` updates 15 source and version files in both copies.
  The repository records material paths, sizes and selected hashes. Keep
  study assets external and stage them separately before running a battery.
- **GEN2020.** [Gaze display and diagnostic checks](native-development.md#checking-lab-diagnostics)
  passed. See the [remaining engine and task work](native-development.md#gen2020-review-status).

## Next experiment

The [driver trace and wait flag controls](presentation-clock.md#where-the-second-refresh-goes)
show that the PTB wait flag alone loses onset timestamps. Use the Metal
prototype as a reference to test shorter queues. The [direct display
test](presentation-clock.md#checking-direct-display-on-the-m1-pro)
reduced commit-to-display delay but left occasional repeats. The [operator screen
comparison](presentation-clock.md#operator-screen-comparison) favoured a
dedicated background. [GPU logging and optical flicker tests](presentation-clock.md#desktop-gpu-activity-and-flicker-phase)
support testing a clean presentation account with the ordinary desktop and
live preview first. Check phase, pulse widths and late frames together.
Keep synchronous presentation for tasks that need confirmed onsets. Test
[one pending frame](presentation-clock.md#waiting-for-the-next-refresh) with
full TE drawing. [Polling after the wait in GAP](presentation-clock.md#polling-after-the-wait-in-gap)
made gaze fresher but increased long animation intervals. Keep ordinary
polling while investigating the time taken after presentation.
Assess the [earlier GAP hit check](presentation-clock.md#gap-after-the-stimulus-lookup-fix)
separately because it shifts the recorded response time.
Test keyboard control, trial status and AOI drawing with an operator.
Repeat the [external comparison](../tests/preview_timing.md) on the intended
machines and compare OBS off and on.
Keep both cold and warm results. Review sustained slow intervals and
estimated flicker rates in the per-trial timing summary. Separate
intentional waits from frame-counted motion, particularly in ms.
Session qualification and wider task equivalence remain open. Test
audio, movie playback, eye tracking and markers separately. Agree acceptance
limits before using a configuration for timing-critical acquisition.

## Where the other copies fit

`~/codex/TaskEngine2` was the original timing workspace. `RCTdisplay_1553`
contains extra RCT1 controls and `task-engine-audio` contains earlier audio work.
The Windows `timing-mac` and `taskAudit_20261214_161111` folders are historical
snapshots. Preserve their local changes. Edit the guides here for future work.
The Mac could read GitHub but could not authenticate a push during setup.
The authenticated Windows GitHub CLI published the same commits via a Git
bundle. If that route is needed again, compare the new branch tip on both
machines and GitHub and check that `master` is unchanged.
