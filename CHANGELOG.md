# Task Engine changelog

Record changes to `dev-v1` here, newest first. For each entry, include the date,
what changed for task authors or operators, any effect on recorded data, and
how the change was checked. Group entries under a release number when tagged.

## Unreleased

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
  still require validation. The rendering check uses the existing manual
  test cleanup sequence. A separate issue remains in `tePresenter.Shutdown`
  when it calls `delete` on log entries stored as structs.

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
