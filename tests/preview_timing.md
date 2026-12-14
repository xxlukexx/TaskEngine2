# Checking the operator preview

**Development settings, 14 December 2026.** The historical comparison uses
`blocking`. The current development default `immediate` still needs qualification
on each setup. See the [v1 timing architecture](../docs/timing-architecture.md)
for the release criteria and [Mario Kleiner's comparison of presentation paths](https://psychtoolbox.discourse.group/t/experimental-direct-opengl-to-metal-presentation-backend-for-psychtoolbox-on-apple-silicon/5811/11)
for context on newer PTB versions.

The main display still uses a synchronised asynchronous flip. Task Engine
submits that flip first, draws the operator preview, and collects the main
flip timestamp before returning. Only the operator's window uses the
following options. Set them before opening the window.

```matlab
pres.PreviewFlipMode = 'immediate';
pres.PreviewMaxFPS = Inf;
```

- **immediate** (default) uses PTB Flip with dontsync 2. The operator may
  see tearing. A driver can still block inside the call.
- **queued** uses dontsync 1. This requests retrace without an explicit
  wait. On the Mac tested here the call itself often took long enough to
  limit the main display to 60 fps.
- **blocking** restores the original paired AsyncFlipBegin and AsyncFlipEnd
  for the preview. Use this when comparing with earlier sessions or when
  preview flip timestamps are needed.

During animation, a finite PreviewMaxFPS limits how often the presenter
requests a preview based on elapsed time between RefreshDisplay entries.
It skips preview composition and presentation on intervening frames.
The timing graph and eye tracker still update. The first frame of an
animation and individual updates outside animation bypass the cap.

## Running the comparison

For a laptop without an external monitor, use the
[native internal check](../docs/native-development.md#checking-a-change).
The R2026a run checked image submission and shutdown. PTB reported sync
failures. The external results below used R2021a and PTB 3.0.18.

Use a fresh MATLAB desktop session with the repo and tests folders on the
path. On the native checkout use `startTaskEngineDev` first.
[manual_frame_timing](manual_frame_timing.m) assumes PTB screen 1 is the external 34-inch monitor and
screen 0 is the laptop. Both screens need to be awake. Use a new output
folder each time.

```matlab
folder = tempname;
[frames, setup] = manual_frame_timing(folder, false, 500);
```

The second argument is SkipSyncTests. Set it to true only for diagnostic
runs if strict sync tests fail. The test compares the three modes, a 30 fps
cap on immediate mode and a main-only control, then reverses the order.
All conditions include the timing graph work. Each block retains 40 warm-up
rows, excluded from the summary. Rebuild the summary from the raw MAT file
with `summary_frame_timing(folder)`.

## Reading the results

PreviewSyncLevel is 0, 1 or 2 for blocking, queued or immediate and NaN
if no preview flip was requested. Only blocking supplies preview flip
timestamps. PreviewSubmitMs includes driver stalls in the flip request.
SubmitAfterStimMs measures time from the previous main stimulus onset to
the current main request. Compare it with the nominal refresh interval.
A request can still miss a refresh even when made inside that interval.

LongIntervals counts intervals at least 1.5 times the nominal period.
ShortIntervals counts intervals below half the period. These are software
timing diagnostics. To establish physical onset, measure the external
display with a photodiode. The test does not record video or read pixels
back from the GPU.

## Optical diagnostics

1. For frame identity on the 3440 × 1440 external display, film
   [manual_camera_timing](manual_camera_timing.m). Start recording before
   pressing Space or clicking. Use [decode_camera.py](decode_camera.py)
   with the original file and the measured capture rate. Check for retiming
   and dropped camera samples. A short smoke test does not validate timing.
2. For the actual stimulus, [rct1_camera_timing](rct1_camera_timing.m) needs
   the separate `vis_ss` task. Supply its folder as the fourth argument.
   It replays the first six trials twice in silent mode, reversing the order
   of the two preview modes when requested. Record the icon and light patch.
   The separate draw-only, disabled, direct and delay controls in the historical
   comparison used an experimental checkout. They are absent from this replay.
3. The two camera scripts explicitly relax PTB sync checks. Use them for
   diagnosis only. Run strict setup checks separately. Keep raw data outside
   the checkout and preserve results before rerunning an analysis in a folder.

## What the camera tests showed

These experiments were separate from `manual_frame_timing`. See the
[evidence register](../docs/evidence/README.md) for the run mapping. We used one M1 Pro
MacBook Pro, MATLAB R2021a, PTB 3.0.18, an external U34E2M and a Pixel 9 Pro at
240 fps. PTB reported sync failures during the 60 Hz comparisons. Treat these
runs as diagnostic evidence.

- At 100 Hz, the [frame counter](../docs/evidence/counter-100Hz.csv) advanced
  at 89.49 IDs/s with blocking preview and 99.87 with immediate preview.
- At 60 Hz, the [first two RCT1 replays](../docs/evidence/RCT1-60Hz.csv) showed that
  immediate preview could also run too fast. Test long **and** short intervals.
- In the [48-trial comparison](../docs/evidence/RCT1-displays.csv), the 15 Hz trial
  measured 13.69 Hz with blocking preview on first use, 14.80 on repeat,
  14.99 with immediate preview and 18.06 with preview updates disabled.
  Disabling updates left the window open. The separate direct-rendering
  control bypassed TE layers and still used PTB. It did not test native Metal.
- With both displays set to 60 Hz, imposing a minimum 16.67 ms gap between
  main and preview submissions reduced the 15 Hz stimulus to 10.00 and
  10.06 Hz on the two passes. The gap included preview work. See the
  [measured gaps and optical rates](../docs/evidence/RCT1-displays.csv).

## How to interpret the clocks

[te_display_clock.c](te_display_clock.c) records callback time, Core Video
`inNow` and `inOutputTime` as `CallbackSecs`, `NowSecs` and `OutputSecs`.
In the [paired 60 Hz run](../docs/evidence/README.md#historical-external-runs), the
5th–95th percentiles of consecutive `NowSecs` differences were 15.12–18.20 ms.
The same percentiles for `OutputSecs` both rounded to 16.674 ms. That regularity
describes the predicted refresh cadence. It cannot identify a displayed TE frame.

The [luma extractor](extract_pixel_luma.py) assumes the original camera crop
and 8× playback stretch. The [analysis script](analyse_rct1_camera.py)
expects the original 12-trial layout, thresholds, `optical.csv`, `events.csv`,
`frames.csv` and a separate `clock.csv`. Recheck those assumptions for every
new capture. The [clock helper](te_display_clock.c) can temporarily change
the external display mode. Record the starting mode and verify it afterwards.

For camera analysis, compare consecutive visible
icon onsets within a trial. Keep the 15 ms light patch as a separate check.
It can expire before a flip or appear without a detectable icon onset.
The analysis matched clocks with a constant offset per recording. It estimated
each refresh using the first `OutputSecs` at or after `StimSecs - 0.0016`.
The 1.6 ms allowance came from the first run. Keep it out of production
scheduling until independently validated.

For a new setup, compare the deployed preview mode with a control under the
same task load. Record both display modes, include the first trial and reverse
the order on repeat. Check physical frame identity with the counter and
stimulus timing with the actual task. A near-perfect mean frequency can hide
individual early and late cycles. See the [interval errors and limitations](../docs/timing-architecture.md#how-well-did-the-clocks-agree).
