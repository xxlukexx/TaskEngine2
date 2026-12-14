# Task Engine v1 development handover

**14 December 2026 · Development branch `dev-v1` · External timing unqualified**

This branch is the authoritative home of the v1 design, validation results and
next steps. The [changelog](../CHANGELOG.md) records what changed. The existing
TE banner still says 0.91 Beta. The branch name describes work towards v1.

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
| How do we protect existing studies and data? | [Task migration plan and audit](task-compatibility.md) |
| How do we measure rendering and preview costs? | [Preview and camera protocol](../tests/preview_timing.md) |
| What did the native build use? | [Dependencies, startup and tests](native-development.md) |
| Which audio checks already exist? | [Sound playback](sound-playback.md) |
| Where is the earlier analysis documentation? | [Analysis database](teAnalysisDatabase.md) |

## Current priorities for input replay and GEN2020

**Tobii gaze port tested on 14 December 2026.** The
[stored gaze and AOI checks](native-development.md#checking-tobii-window-coordinates)
passed with simulated input. Check the physical display area before lab
rollout. The [trial variable comparison](native-development.md#comparing-shared-trial-variables)
covers `CurrentVariables` and the restored `ev_*` fields.

Steps 1–5 have passed their targeted checks. Keep the remaining task
runs for full testing. See [GEN2020 review status](native-development.md#gen2020-review-status)
for outstanding engine decisions and the eight lab task differences.
Reuse the Mac's shared MATLAB R2026a desktop when available. The last
session was `TEDev1797280401015`. Check the session and paths before use.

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
  No external or optical measurement was made on this stack.
- **Resource checks.** Both preview modes passed repeated window setup and
  shutdown with other PTB resources open. See the [synthetic session checks](native-development.md#checking-resource-cleanup)
  before changing data handling.
- **Event persistence.** The GEN2020 flush ordering fix recovered seven
  pending rows in the [deferred session test](evidence/README.md#deferred-event-checks).
  A saved log can include events after `session_offset`. Use the event
  timestamps. Historical files have not been repaired.

- **Shared task source.** The companion `TaskEngineTasks` repository starts
  at `47139a7` on `main`. Copies are in `~/codex/TaskEngineTasks` on the Mac
  and `TaskEngineTasks` in the Windows workspace. No remote is configured.
  All 211 MATLAB files at import matched the [inventory](evidence/source_inventory.csv).
  Commit `39a450e` updates 15 source and version files in both copies.
  The repository records material paths, sizes and selected hashes. Keep
  study assets external and stage them separately before running a battery.
- **GEN2020.** [Gaze display and diagnostic checks](native-development.md#checking-lab-diagnostics)
  passed. See the [remaining engine and task work](native-development.md#gen2020-review-status).

## Next experiment

When an external monitor is available, first record the actual display modes,
scaling, PTB backend, engine commit and stimulus configuration. Establish the
reference at the intended refresh rate. Run the [external comparison](../tests/preview_timing.md)
with sync checks requested. Retain warnings, first-use behaviour and repeat
runs. Film a frame counter and the actual stimulus. Compare interval errors,
phase and missed exposures with preview blocking, immediate and suppressed.
A failing sync check leaves the configuration unqualified even if a diagnostic
run completes. Keep the historical RCT1 task unchanged for the first comparison.

Still open are explicit scheduled pacing, automatic preview suppression based
on time remaining, session qualification and task-by-task equivalence. Test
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
