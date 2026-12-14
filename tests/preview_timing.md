# Checking the operator preview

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

Use a fresh MATLAB desktop session with the repo and tests folders on the
path. This test assumes PTB screen 1 is the external 34-inch monitor and
screen 0 is the laptop. Both screens need to be awake. Use a new output
folder each time.

```matlab
[frames, setup] = manual_frame_timing(tempname, false, 500);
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
