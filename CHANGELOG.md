# Task Engine changelog

Record changes to `dev-v1` here, newest first. For each entry, include the date,
what changed for task authors or operators, any effect on recorded data, and
how the change was checked. Group entries under a release number when tagged.

## Unreleased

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
