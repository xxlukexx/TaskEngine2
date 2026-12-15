# Task Engine changelog

Record changes to `dev-v1` here, newest first. For each entry, include the date,
what changed for task authors or operators, any effect on recorded data, and
how the change was checked. Group entries under a release number when tagged.

## Unreleased

### 2026-12-15 — Growing Metal frame storage

- Live Metal starts with two million frames and reserves whole extra blocks
  before a submission would exceed the current capacity. Each growth is
  logged in `host.log` and may delay the next frame. Both Core Video logs
  grow independently. Shutdown waits for CSV export while it makes progress.
  Rebuild teMetal, teMetalHost and teMacRefresh together.
- On the M1 Pro, the [storage test](tests/metal/metalGrowth.cpp) verified
  2,000,001 records and clock samples including a pending callback. Adding
  a second frame block took 15.5 ms in this offline test. The eight-frame
  test build confirmed 108/108 live presentations over 13 expansions.
  A 20-frame sequence crossed two block boundaries and the pseudoterminal
  received all eight expected test bytes in order.
- The installed build passed the 108-frame check and the two-task RCT2_2
  rehearsal. Software preflight measured 99.98 Hz direct and queued.
  The 15 Hz trial logged 75 onsets at 15.007 Hz. Neither test establishes
  physical exposure or substitutes for a multi-hour recording.

### 2026-12-15 — Queued FaceERP in the companion tasks

- FaceERP 5 uses PlaySequence on the external Metal setup. The
  [timing review](docs/faceerp.md) matched 648 phase events to confirmed
  drawables across 216 trials. Within-trial throughput rose from 95.4 to
  98.7 Hz. Median image exposure changed from 520.1 to 500.1 ms.
- A final 36-trial rerun checked all 108 restored lightpatch log entries.
  The tests used the log relay. Physical EEG timing is still unverified.

### 2026-12-15 - asynchronous Metal presentation

- On the 100 Hz external Metal setup, ordinary calls now prefetch a
  drawable and return with at most one frame pending. The task may receive
  a future estimate. Use `RefreshDisplay('confirmed')` at boundaries or
  `MetalAsync = false` for synchronous calls. Rebuild both native components.
- Timing MAT files retain the task return and predicted onset alongside
  confirmed times and the prediction error. The original numeric task
  outputs remain as returned. Buffered markers and queued sequences still
  use confirmed times. PTB startup and flip behaviour are unchanged.
- The [comparison](docs/async-metal.md) covers the master task replay,
  FastERP compatibility and the outstanding movement issue in ms.

### 2026-12-15 — 1.0-alpha.1 on Apple silicon

- The [v1 guide](docs/v1-alpha.md) covers the repeatable native build,
  explicit PTB or Metal startup, preflight and task updates. Normal startup
  keeps the test harness off the path. PTB remains the default.
- The tracker retains taskversion on each trial. Software records the
  runtime, backend and source digests with trial GUIDs. A resumed run
  preserves its earlier software record when available.
- The timing summary reports repeated two-refresh intervals, slower
  animation and measured vis_ss icon rates. Untargeted intervals have no
  deadline estimate. The queued path is active in companion vis_ss v4 on
  Metal. The harness uses staged companion tasks and study materials.
- On one 100 Hz M1 Pro setup all 42 master entries, 23 RCT1 blocks and
  90 GEN2020 trials completed. RCT1 and GEN2020 event order and ownership
  matched their prior queued and direct references. Master fields and
  bounce counts still need review. See the guide for the optical, OBS,
  serial loopback and sample-to-reward results and remaining hardware work.

### 2026-12-15 — Correct online GAP counts

- The external master and staged GEN2020 GAP version 5 use the displayed
  target side to select the opposite region in both standard and EEG
  trials. The permitted proportion remains at most 25%. This affects
  online flags and counts. Offline validity and both SRT definitions are unchanged.
- [Replay and boundary checks](docs/presentation-clock.md#gap-online-validity)
  passed on the development Mac. The same saved synthetic gaze now yields
  60/60 valid trials, up from 24/60.

### 2026-12-15 — Record a second SRT in the external GAP task

- GAP version 4 adds [sample-based SRT and both endpoints](docs/presentation-clock.md#gap-sample-based-srt)
  alongside the historical command interval. The master and staged GEN2020
  trials hold the initial reward size until the first throb keyframe.
  Event order, validity and the EEG variant are unchanged.
- Verified 24 simulated trials against frame, event and gaze records.
  Seven AOI and SRT tests passed. The GEN2020 smoke test now saves only
  its selected trials with their original indices. Its two-trial plan
  passed the checker. Full runs retain the complete plan.

### 2026-12-15 — Test gaze polling after presentation in GAP

- [Four private 12-trial runs](docs/presentation-clock.md#polling-after-the-wait-in-gap)
  with the earlier GAP hit check saved a mean 11.6 ms from simulated shift
  to reward when polling late. Animation intervals above 25 ms rose from
  4.4% to 23.7%. The presenter and lab task retain their existing order.

### 2026-12-15 — Remove the stimulus lookup stall after playback starts

- [teCollection.LookupIndex](teCollection.m) compares scalar stimulus handles
  by identity. Play and stop still find all matching entries. Key and other
  object lookups retain their previous behaviour. No task or recorded field
  changed. The earlier return can change later event times and trial validity.
- On the development Mac, 11 collection, AOI and replay tests passed.
  In a [12-trial GAP replay](docs/presentation-clock.md#gap-after-the-stimulus-lookup-fix)
  median reward PlayStim took 1.83 ms. Both replays guarded a zero-size
  animation in private copies. Only the second moved the gaze check.
  The optional GAP review now splits drawing, submission and presentation.

### 2026-12-15 — Measure GEN2020 gaze responses on the external display

- Extended the [GEN2020 ET test](docs/native-development.md#gen2020-et-on-the-external-display)
  with opt-in synchronous Metal and playback tracing. The optional second
  GAP review output separates dwell, gaze updates, task decisions, sound
  startup and presentation. Existing study scripts and output fields are unchanged.
- [All 90 trials completed](docs/presentation-clock.md#gen2020-gaze-responses-on-metal).
  Event order and schema matched the earlier run. Only 24 of 60 correct GAP
  shifts passed the lab validity rule. Two short private controls isolated
  the reward playback delay and one extra update in the task loop.

### 2026-12-15 — Queue prepared frames and buffer participant markers

- Added [CaptureFrame and PlaySequence](tests/metal/README.md#playing-a-sequence-in-a-task)
  for the experimental live Metal presenter. Ordered sequences retain all
  images. VSSR can resynchronise to the refresh grid after a hold.
- Raw and registered events now accept `'on_next_refresh'`. Existing numeric
  calls keep their immediate behaviour. The optional native serial relay
  records write times separately from the event time.
- [RCT1 checks](docs/presentation-clock.md#queued-vssr-and-buffered-events)
  recorded all 23 entries of the abbreviated battery. The matched phone
  comparison found 162 original and 310 queued icon onsets. Trial fields
  were preserved. Fourteen automated checks passed. Mac loopback tests
  covered three serial formats, with no physical EEG hardware connected.
  The study source and default presentation backend were unchanged.

### 2026-12-15 — Trace use of display times and EEG events

The [battery audit](docs/task-compatibility.md#who-uses-the-returned-display-time)
classifies 42 task entries and checks display and dispatch times in saved
logs. It identifies an English reading marker mismatch and delayed ERP event
dispatch. No task, relay or recorded data changed.

### 2026-12-15 — Test single-refresh confirmation on the external Mac display

Recorded [native tests with the Pixel](docs/presentation-clock.md#waiting-for-the-next-refresh).
Neither native full screen nor requesting one frame from the display link
sustained 100 updates/s when each draw waited for the preceding confirmation.
The probe lives outside the checkout. No TE behaviour or data format changed.

### 2026-12-15 — Profile simulated gaze through Metal

Added an optional profiling build and two bench tests for gaze response.
The [profile](docs/presentation-clock.md#gaze-latency-profile) covers 3,840
TE draws, a 1,600-draw control and separate cached-image tests. A fresh
poll reduced median response from 44.7 to 29.0 ms with preview. The tests
write separate timing files. Task defaults and study data are unchanged.

### 2026-12-15 — Experimental Metal presentation from TE

- Added opt-in `tePresenter.StartMetal`, live frame transfer, confirmed
  display times, [camera and GAP tests](tests/metal/README.md#te-integration)
  and a shared Metal battery mode. Ordinary calls still wait for presentation.
  The [queued RCT1 test](docs/presentation-clock.md#metal-inside-task-engine)
  changes only a staged trial and records native times in the separate clock.
  No study source or default PTB path was switched to Metal.
- The Pixel counted all 620 icon onsets across two queued runs. The ordinary
  path remained near 50 updates/s. Five repeated GAP rewards spent about
  100 ms in PlayStim. All 28 focused tests passed. The battery retained five
  existing failures and two tasks differed in event count.

### 2026-12-15 — GPU activity and flicker phase

- Added an [optional GPU logger](tests/metal/README.md#optional-gpu-diagnostics)
  for the M1 Pro. [Sixteen desktop runs and two Pixel recordings](docs/presentation-clock.md#desktop-gpu-activity-and-flicker-phase)
  tested background activity and a separate phase correction prototype.
  The 30 Hz operator preview stayed on. No production presenter, RCT1 task,
  data schema or machine settings changed.

### 2026-12-15 — Direct display on the M1 Pro

- [The Metal HUD and 16 bench runs](docs/presentation-clock.md#checking-direct-display-on-the-m1-pro)
  showed lower presentation latency with an explicit black external window
  background. Repeated frames persisted with a live preview. No production
  settings, study tasks or output formats changed.

### 2026-12-15 — Operator screen and preview timing

- A [16-run Metal comparison](docs/presentation-clock.md#operator-screen-comparison)
  found fewer repeated refreshes when a plain background hid the desktop,
  including with a live 30 Hz preview. The pilot used a separate bench
  renderer. No change to the presenter, study files or operator controls.

### 2026-12-15 — Experimental native Metal presentation

- Added an isolated [Metal host and C++ MEX](tests/metal/README.md) for
  preloaded images and optical counters. The M1 Pro sustained near 100 Hz
  with delayed per-frame feedback. A minute-long 6,000-frame check recorded
  three double intervals. The MEX rejected invalid codes and surfaced an
  intentional underrun. No existing task, presenter default or output
  schema changed.

### 2026-12-15 — Localising the external slowdown

- [Plain PTB tracing and two Pixel controls](docs/presentation-clock.md#where-the-second-refresh-goes)
  placed the delay after submission. Disabling the presentation wait took
  the rate from 50 to 95–100 images/s but lost timestamps and still held
  occasional frames. No changes to the presenter, tasks or study data.

### 2026-12-15 — External monitor and Pixel validation

- [Camera checks on the native M1 Pro](docs/presentation-clock.md#external-monitor-on-15-december-2026)
  reproduced half-rate flicker at 60 Hz. Plain PTB also advanced at about
  50 frames/s on a 100 Hz monitor with and without the TE display link.
  PTB and matched Core Video intervals agreed with the phone. The regular
  display clock alone missed the slowdown. Keep this setup out of
  timing-critical acquisition. No runtime, task or data format changes.

### 2026-12-15 — Internal-panel OBS comparison

- [Four matched batteries](docs/master-timing.md#obs-on-the-internal-panel)
  and separate scheduled checks measured the effect of OBS capture and
  recording. One Apple VT trial slowed to 10 Hz for 19 cycles. No sustained
  frequency halving was observed. No task code or data format changed.

### 2026-12-15 — Native Mac GStreamer upgrade

- The development Mac's [native PTB build](docs/native-development.md#native-matlab-runtime-on-15-december-2026)
  uses GStreamer 1.28.10 from the user framework folder. The system
  installation and study tasks are unchanged.
- The full battery shut down cleanly with unchanged task statuses and
  row counts. After correcting PTB's separate GObject load path, three
  sound reload checks and a five-block battery also completed cleanly.

### 2026-12-15 — Reproducing the macOS audio hangs

- Added a [standalone GStreamer test](docs/native-development.md#investigating-macos-audio-hangs)
  for position queries and shutdown. Both original Mac stalls reproduced
  with one muted WAV on 1.20.3. Two native samples of each stall matched
  the waits in the MATLAB traces. The PsychPortAudio control completed
  225 silent plays. No changes to task behaviour, recorded data or the
  installed runtime.

### 2026-12-15 — Shared master battery and AOI overlay

- [Run several lists in one TE session](docs/master-timing.md#one-session-for-several-tasks).
  Repeated tasks get their own timing and input files, linked to the shared
  tracker by log ranges. The isolated entry point remains available.
- Audited 37 completed blocks in one Mac session. All matched isolated
  field names and row counts. Five existing tasks failed. After the tracker
  saved, CoreAudio hung on GStreamer shutdown. Added explicit fixation
  sound stops between lists. A five-block repeat shut down successfully.
  All 42 automated tests passed on the development Mac.
- Omit stale AOI textures from compositing when areas have been cleared.
  This changes overlay visibility only. No extra display flips or changes to
  recorded gaze. Preview readback on the Mac confirmed zero residual pixels
  with an empty collection, including the transition from GAP to video.

### 2026-12-15 — Master task timing harness

- [Replay the master task tree](docs/master-timing.md) with isolated
  sessions, staged media, simulated gaze and operator input. Reports
  distinguish timing evidence, partial failures and task data checks.
  No study task, participant data format or default timing behaviour changed.
- Checked 48 folders on the internal Mac panel. Four exclusions, one
  chooser and one empty folder left 42 presentation entries. Of these,
  34 recorded, three need review and five failed. Diagnostic changes
  were confined to private copies. All 40 automated tests passed.
  External timing and physical exposure remain unverified.

### 2026-12-15 — Opt-in presentation timing and real-task replay

- [Recording and scheduling](docs/presentation-clock.md) preserve the existing
  presenter return values and animation table. The new MAT file captures
  scheduled and isolated calls, preview decisions, replay samples, event
  dispatch and optional Core Video predictions. The opt-in preflight reports
  software failures. No hardware configuration has been qualified.
- Sequences use absolute targets and can suppress previews. LightPatchOn
  accepts an optional flip count. The no-argument timeout remains unchanged.
  Added a second synthetic Tab for short speechpic checks.
- [Native results](docs/presentation-clock.md#internal-results-on-1415-december-2026)
  cover 38 passing tests, fixed replay, two 90-trial runs, shorter shared
  tasks, audio checks, first-use costs and injected delays. The full task
  outputs agreed on schema and event order. Short vis_ss event counts
  varied with loop rate. Investigate cold starts and reward playback.
  No lab tasks, study files or trial measurements were rewritten.

### 2026-12-14 — Preserve partial results from interrupted trials

- [Trial recovery](docs/native-development.md#recovering-interrupted-trials)
  saves published CurrentVariables rows with error details and keeps the
  separate trial_error entry. An explicitly empty struct array contributes
  no trial rows. A single hstruct can contain multiple result rows.
- Fatal EEG errors trigger a best-effort save of interrupted rows before
  the original exception stops execution. Debug mode remains unhandled.
- The native Mac fixture verified the fast and final tracker saves,
  including legacy ECK calls and simulated EEG failure. All 31 unit tests
  and the short GEN2020 comparison passed. The physical relay remains untested.

### 2026-12-14 — Keep task stimuli open through the last trial

- [ExecuteList](docs/native-development.md#checking-task-boundaries)
  now records one onset and offset per continuous task block. This removes
  extra task markers and movie reloads near the end of a list.
- NextTaskWillChange includes the last enabled trial in the requested
  range. Post-hoc calibration runs only when advancing to a different
  enabled task, subject to the existing interval.
- All 11 boundary cases passed on the Mac. The same 24 trials retained
  their task, number and list position. All 31 unit tests and the short
  GEN2020 comparison passed.

### 2026-12-14 — Fixation records, online gaze and optional EEG heartbeats

- [Fixation and gaze](docs/native-development.md#fixation-and-online-gaze)
  now record each fixation and its end reason, preserve inactive targets and
  enforce fresh dwell for Hit. Expect possible changes in response latencies,
  trial validity and reward decisions. The gaze buffer layout is unchanged.
- [EEG heartbeats](docs/native-development.md#optional-eeg-heartbeat) default
  to off. GEN2020 opts in through a staged setup. The GEN2020 relay reports
  host writes and resets. Test the physical signal before deployment.
- All 31 unit tests and the short paired task harness passed. A recording
  relay and a serial stub covered idle scheduling, suppression and failures.

### 2026-12-14 — Share trial variables through nested calls

- ExecuteList lowercases trial inputs before creating the shared hstruct.
  teReadyForTrial now keeps that handle. Saved trial fields remain lowercase.
  Scalar marker timestamps and fields from nested calls can now appear in
  the saved row. The independent event stream preserves repeated events.
- [Before and after tests](docs/native-development.md#comparing-shared-trial-variables)
  retained nine rows and 41 event records. All 32 populated timestamps
  matched. Foodpref inherited seven image fields. The separate task checkout
  at `39a450e` removes six redundant conversions. All 27 unit tests passed.

### 2026-12-14 — Match Tobii AOIs to saved gaze

- Ported the GEN2020 lab return value in `teEyeTracker_tobii.UpdateGaze`.
  With window limits enabled, online AOIs now receive the same coordinates
  as the saved buffer. AOI history and gaze-contingent outcomes can change.
- [Native checks with simulated Tobii input](docs/native-development.md#checking-tobii-window-coordinates)
  found bitwise identical 94,610 × 33 gaze matrices before and after the
  change, with limits on and off, in both normal and fast saves. Peripheral
  hits now agree with the stored gaze. Hardware verification remains open.

### 2026-12-14 — Follow active AOIs and test the GEN2020 ET battery

- `teEyeTracker_replay.FollowAOIs` selects an online synthetic observer
  with configurable latency, dwell and deterministic jitter. It targets
  the newest active area first and uses the normal storage and AOI paths.
  Only this mode preserves an initially inactive target during AOI reset.
- [Native battery checks](docs/native-development.md#following-active-aois)
  ran all 90 registered trials on the internal panel. All 60 GAP trials
  passed. The lab task code reported an inverted no-look flag on all 16
  visual searches. A separate video skip test confirmed that Tab worked
  but the task still saved `skipped = false`.
- The separate [TaskEngineTasks fixes](docs/native-development.md#gen2020-task-reporting-fixes)
  corrected both flags. Checks covered 16 first looks, one no-look trial,
  three skips and one natural ending. No historical data changed.
- [Saved session checks](docs/native-development.md#gen2020-gaze-and-event-comparisons)
  reproduced the coordinate mismatch and the split between CurrentVariables
  and returned trial data. All 180 GAP timestamps checked matched event rows.
  The later Tobii and shared trial variable changes are recorded above.

### 2026-12-14 — Replay gaze and keyboard from the same flip

- Added [teEyeTracker_replay](teEyeTracker_replay.m) for scheduled x/y
  samples or existing 33-column gaze rows. It rebases the three clocks,
  preserves gaps and missing data and delivers stored coordinates to AOIs.
  Synthetic sessions identify the tracker in the log and gaze file.
  Existing tracker classes are unchanged.
- [Internal panel checks](docs/native-development.md#checking-gaze-replay)
  matched four keyboard and gaze trials with window limits set before
  each session. All 23 tests passed. Changing limits during a running
  session separately exposed an existing window reopening error.
- The two-keyboard check also passed. Four live taps and their replays
  matched, and two operator quit presses worked during participant replay.

### 2026-12-14 — Replay keyboard responses through the presenter

- Added opt-in `StartKeyboardReplay`, `StopKeyboardReplay` and `KeyHeld`.
  Live and scripted inputs share the existing task queries and session
  commands. Only scripted runs add `keyboard_replay` log rows. Real quit
  requests remain available and require separate confirmation from scripts.
- Fixed release-only polls and false any-key releases. The third query
  output is now elapsed seconds since the event on the PTB clock. The
  second output remains the original `GetSecs` timestamp. Switching roles
  clears the previous poll, even when roles share a device.
- Keyboard gaze uses the mouse sampling clock. Fast polling can now yield
  more gaze rows and different AOI decisions. Replayed Space holds resolve
  at each sample time. Live gaps repeat the current state. The 33 gaze
  columns and the mouse timing calculation are unchanged.
- [Mac checks](docs/native-development.md#checking-keyboard-replay) passed
  all 19 tests, scripted sessions and mouse sampling. The ordinary session
  matched the pre-change fixture across 58 log rows, lists, registered
  events and the 60-frame timing table checks.

### 2026-12-14 — Keep mouse gaze sampling independent of polling

- `teEyeTracker_mouse` returns a sample on the first poll and keeps the
  fractional interval between calls. Changing rate starts the new interval
  at the last stored sample. After a gap, the latest mouse position still
  represents every sample due. It cannot recover intervening movement.
- Mouse sessions can now contain more gaze rows and trigger different AOI
  decisions. The 33-column format is unchanged. Tobii and keyboard input
  are unchanged.
- [Mac checks](docs/native-development.md#checking-mouse-sampling) at 60 Hz
  recovered eight samples from 30 rapid polls, previously zero. Irregular
  polling, a 100 ms gap, a rate change and AOI timestamps passed, along
  with the 15 unit tests and the GEN2020 diagnostics.

### 2026-12-14 — GEN2020 gaze preview and diagnostics

- Gaze rendering handles a single sample, ignores invalid eyes when averaging
  and skips invalid face geometry. Raw gaze and online AOI calculations are
  unchanged. Playback reports its filename when `FullDebugOutput` is enabled.
- `AddLog` snapshots handle-backed result rows, skips empty result arrays
  and keeps batches in input order. Missing targets or stacks now produce
  a `trial_error` row with `unknown_trial`, an empty filename or a NaN line
  number as applicable. No new fields are added to successful trials.
- [Native checks](docs/native-development.md#checking-lab-diagnostics) passed
  on the internal panel. The 58 saved log rows, event registry and frame
  states matched the previous fixture. No Tobii, EEG or task changes were
  brought across. Physical timing remains unverified.

### 2026-12-14 — Save pending relay events in the current tracker

- Ported the GEN2020 lab fix to `tePresenter.FlushBuffer`. Relays now append
  pending rows before TE copies the log to the tracker. This applies to
  checkpoints and the final save. Existing data files are unchanged.
- Affected saves gain the previously omitted rows. At session end they can
  follow `session_offset` in storage order. Event timestamps, dispatch and
  file formats are unchanged.
- [Native tests](docs/evidence/README.md#deferred-event-checks) reproduced the
  old failure, checked repeated saves for duplicates and recovered all seven
  missing events. All 15 unit tests and the 120-frame rendering check passed.

### 2026-12-14 — Presenter resources and reopening windows

- Closing a draw pane releases its actual offscreen window. Reopening the
  display builds the main window, preview and layers once and restores prepared
  media. TE releases its own windows, movie preview frames, splash and video
  stamp textures. Other open PTB windows survive shutdown.
- Closing the display restores priority and graphics memory settings. Shutdown
  releases TE keyboard queues, ends TE keyboard suppression and restores the
  original PTB preferences. Failed setup also unwinds acquired resources.
  Collection updates discard retired dynamic property handles.
- [Mac checks](docs/native-development.md#checking-resource-cleanup) covered
  failed setup, repeated opens, both preview modes and 15 unit tests. The
  synthetic session preserved trial payloads, event order and fixed times,
  timing columns and frame states. Reopening can produce fewer redundant
  setup log entries. No acquisition, event dispatch or save format changed.
- The [comparison](docs/evidence/README.md#native-internal-runs) also exposed
  a pre-existing deferred log issue. Seven pending events were absent from
  the short saved session on both revisions without an explicit relay flush.
  This change leaves that behaviour in place. Full studies remain untested.

### 2026-12-14 — Presenter startup, repeated shutdown and diagnostics

- The presenter releases its splash screen on normal return or constructor
  failure. Calling `Shutdown` again on a deleted presenter leaves the current
  PTB windows alone. `SelfTest` checks `teEventCollection` and `teLayers` in
  place of the obsolete `teLogItem` dependency.
- Creating a stimulus preserves MATLAB's warning setting for missing
  subscripts. Unknown layer fields identify the field and layer. An invalid
  write no longer registers a new layer name. Missing list variables and
  missing tracker roots report the requested name and path.
- [Native checks](docs/native-development.md#checking-a-change) passed in
  R2026a with ARM64 PTB 3.0.22.4. All 14 unit tests passed. The 120-frame
  run retained the previous 40 timing columns and four frame-state fields.
  Both windows still failed sync checks. No task, event or save format was
  changed. Full study output equivalence remains untested.

### 2026-12-14 — Development handover and evidence

- Made the [v1 handover](docs/index.md) the starting point for agents and
  maintainers. Consolidated native build notes, timing decisions, preview
  tests and the task compatibility review on `dev-v1`.
- Linked the [evidence register](docs/evidence/README.md) to portable benchmark
  summaries. Checked 211 source hashes and recalculated the clock comparison
  over 3,436 follow-up intervals. These are historical measurements.
- Documentation and summaries only. No runtime or study data format change.

### 2026-12-14 — Presenter shutdown

- Fixed `tePresenter.Shutdown` failing on ordinary struct log entries. MATLAB
  now releases the log buffer with the presenter. The log format and the
  tracker save path are unchanged.
- Extended [the native rendering check](tests/manual_native_te.m) to call
  `Shutdown` with both windows open and verify that the presenter and PTB
  windows are gone before fallback cleanup runs.
- Reproduced the failure on the Mac before the fix. The same 120-frame check
  passed afterwards with native MATLAB R2026a and PTB 3.0.22.4. All 10 unit
  tests passed. The internal display still reported synchronization failures.

### 2026-12-14 — Native MATLAB development checkout

- Added [startTaskEngineDev](startTaskEngineDev.m) to select this checkout,
  native Psychtoolbox and native Lab Streaming Layer for one MATLAB session.
  See [setup and test instructions](docs/native-development.md).
- Added a [single-display rendering check](tests/manual_native_te.m) that
  saves the timing table and returned flip timestamps outside the checkout.
- Verified on Apple silicon with MATLAB R2026a and a local build of PTB 3.0.22.4.
  Six tests across frame timing, log indexing and file discovery passed.
  The presenter read the built-in keyboard, prepared the internal stimuli and
  logged 120 image frames and 120 immediate preview requests in silent mode.
- Both windows reported synchronization failures on the internal display.
  Physical onset, external display timing, audio playback and eye tracking
  still require validation.

### 2026-12-14 — Frame timing and operator preview

- Started from `master` at `3de5e1f`. The participant display still requests
  synchronized flips. The preview now defaults to `immediate`, which permits
  tearing. Set `pres.PreviewFlipMode = 'blocking'` for the previous behaviour.
  An optional `PreviewMaxFPS` cap skips preview work during animation.
- Extended the timing table with separate timestamps for composition,
  submission and waiting on each window, plus the stimulus count and light
  patch state. The new `Secs` columns use the local PTB clock. Preview onset
  timestamps are unavailable in immediate and queued modes.
- Added `teFrameTiming` to compare consecutive intervals against the intended
  refresh rate. Added [preview comparisons](tests/preview_timing.md), camera
  analysis and a macOS display clock diagnostic. These measurements help
  investigate stalls. They cannot establish which frame reached the panel.
