# Task Engine changelog

Record changes to `dev-v1` here, newest first. For each entry, include the date,
what changed for task authors or operators, any effect on recorded data, and
how the change was checked. Group entries under a release number when tagged.

## Unreleased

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
