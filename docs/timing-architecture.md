# Task Engine v1 timing architecture

[Development handover](index.md) · [Evidence register](evidence/README.md)

**Design decision · 14 December 2026**

Keep MATLAB and Psychtoolbox (PTB) for v1. Preserve the existing task API,
measure the participant display independently and give the operator preview
only the time left before the next stimulus deadline. The 15 December
[experimental Metal path](presentation-clock.md#metal-inside-task-engine)
retains PTB rendering and tests a different owner for final presentation.
The [opt-in PTB scheduler and preflight](presentation-clock.md)
are available for testing. Hardware qualification remains open.

The risk we want to detect is a task that completes normally while delivering
the wrong stimulus. In RCT1 a 15 Hz stimulus could run at 7.5 Hz if the task
advanced at 30 calls per second while assuming 60. The December replays
showed both slow and fast presentation. They did not establish the cause of
the historical site failures.

## Why retain PTB

The existing tasks rely on direct PTB drawing, audio clocks, event relays and
the timing of input and gaze decisions. A second process would add a command
queue and another place to measure latency. A change of language alone gives
us no evidence that the participant sees the intended frame.

- [Mario Kleiner, 18 August 2026](https://psychtoolbox.discourse.group/t/experimental-direct-opengl-to-metal-presentation-backend-for-psychtoolbox-on-apple-silicon/5811/7)
  describes the newer Apple Silicon PTB path. OpenGL and Vulkan share an
  IOSurface. MoltenVK copies the image into a Metal drawable for presentation.
- [Kleiner, 24 August](https://psychtoolbox.discourse.group/t/experimental-direct-opengl-to-metal-presentation-backend-for-psychtoolbox-on-apple-silicon/5811/10)
  explains why a prediction followed by a timestamp after the run is insufficient
  when the experiment needs timely feedback about the preceding flip.
- [Kleiner, 21 September](https://psychtoolbox.discourse.group/t/experimental-direct-opengl-to-metal-presentation-backend-for-psychtoolbox-on-apple-silicon/5811/11)
  compared PTB with direct Metal presentation. He found similar underlying
  presentation commands and a consequential difference in window and
  `CAMetalLayer` setup order. He also reproduced timing failures in standalone
  Metal applications and reported Apple issues FB24682787 and FB24683141.
  The [PTB 3.0.22.4 release notes](https://psychtoolbox.org/PTB-3.0.22-Released.html)
  describe the setup change and continuing timing concerns on macOS 26 and 27.
- [PsychMetal](https://github.com/keiths0/PsychMetal) is a useful independent
  comparator. [Its author's September report](https://psychtoolbox.discourse.group/t/experimental-direct-opengl-to-metal-presentation-backend-for-psychtoolbox-on-apple-silicon/5811/12)
  describes an extra frame of latency to make scheduling predictable in that
  implementation. At 60 Hz one extra frame costs 16.67 ms. Measure this cost
  on the actual configuration before accepting it for a task.

Our external camera tests used PTB 3.0.18 under MATLAB R2021a on an M1 Pro.
We have no local head-to-head measurement of newer PTB and PsychMetal. The direct-rendering
test in our report bypassed TE compositing within PTB. It cannot settle the
choice of graphics API.

## Implementation status

The [native development setup](native-development.md) now runs the same
presenter in R2026a with ARM64 PTB 3.0.22.4 and native LSL. This establishes
a practical route to testing the newer PTB source. Loading the Vulkan MEX
does not tell us which presentation path a particular PTB window used.
Both internal windows failed sync checks. Repeat the external comparison and
record the active backend before attributing an improvement to it.

[RefreshDisplay](../tePresenter.m) defaults to `when = 0`. A continuous
sequence requests half a refresh before each absolute target. Recording
alone leaves the default unchanged. The optional timing file covers all
calls including blanking flips and prompts. The original animation table
retains its composition, submission and return times.
[teFrameTiming](../teFrameTiming.m) computes interval diagnostics against a
supplied nominal rate. [Preview modes](../tests/preview_timing.md) include
an optional rate cap. The cap uses elapsed time since the last preview
request. Within a sequence the presenter also checks time remaining and
can skip preview work. See the [recording procedure](presentation-clock.md)
for the limits of the estimate and the optional Core Video capture.

## Presentation contract

This contract guides testing. A software deadline check is available. Actual
exposure, causal gaze latency and independent trigger times remain unverified.

1. **Keep the existing call.** `[flipTime, flipTimeLocal] = pres.RefreshDisplay`
   returns `teGetSecs(vbl)` and the local PTB VBL time in seconds. Preserve
   `WindowPtr` as the task drawing surface, existing flags and blanking flips.
   Record the requested target, PTB stimulus estimate, return time and any
   later presentation feedback separately. Never silently substitute a prediction.
2. **Make continuous pacing opt-in.** For predetermined sequences, anchor
   targets to a verified refresh and index subsequent targets from that origin.
   Log each missed target. Only advance stimulus phase after a miss when the
   task explicitly allows it. A required two-frame exposure and a periodic
   flicker need different recovery policies. Intentional waits between isolated
   updates do not count as dropped frames.
3. **Budget the preview.** Submit the participant frame first. Skip preview
   preparation and presentation together when time is short. Measure stalls
   inside preview submission as well as explicit waits. Keep input, eye tracking,
   event delivery and movie updates independent of preview suppression.
4. **Preserve scientific time references.** For gaze-contingent trials measure
   latency from the eligible input sample to the visible change. For auditory
   trials retain device onset time. Record dispatch time alongside the event's
   supplied timestamp. Never move a marker to a later flip just because the
   relay dispatched it then.
5. **Keep diagnostics separate.** Link block, trial and presentation sequence
   where known. Include clock domain and the source of each estimate. Preserve
   the legacy data schema and record when a physical estimate is unavailable.

## How well did the clocks agree?

The [Core Video helper](../tests/te_display_clock.c) samples a display clock
outside MATLAB. Apple's [callback documentation](https://developer.apple.com/documentation/corevideo/cvdisplaylinkoutputcallback)
distinguishes current time from the output time for an upcoming frame.
The [PTB 3.0.18.12 fallback source](https://github.com/Psychtoolbox-3/Psychtoolbox-3/blob/3.0.18.12/PsychSourceGL/Source/OSX/Screen/PsychWindowGlue.c#L61-L84)
translates `inNow` before using it. Our helper records raw host times. The
[paired run](evidence/README.md#historical-external-runs) reported basic
timestamping. Comparing the two raw callback fields does not benchmark PTB's
optional translated fallback.

The [preview notes](../tests/preview_timing.md) explain the alignment rule.
We fitted the 1.6 ms allowance on the first recording and kept it fixed for
four subsequent recordings. The table gives mean absolute error in **intervals
between successive icon onsets**, relative to the 240 fps camera. See the [clock summaries](evidence/clock-errors.csv) for the five comparisons.

| External display at 60 Hz | Matched intervals | PTB StimSecs | Core Video aligned |
|---|---:|---:|---:|
| Calibration | 628 | 4.86 ms | 0.68 ms |
| Reversed order | 639 | 4.29 ms | 0.94 ms |
| 60 Hz laptop | 983 | 4.03 ms | 2.14 ms |
| Preview delay sweep | 1,514 | 4.53 ms | 2.74 ms |
| 120 Hz laptop | 300 | 3.61 ms | 0.92 ms |

Across the 3,436 follow-up intervals, alignment reduced mean absolute error
from **4.26 to 2.07 ms**. The 95th percentile increased from 14.71 to
16.69 ms. A typical estimate improved while some estimates still missed by
a whole refresh.

For each follow-up run, take adjacent rows of `onsets.csv` in the same trial
with both camera onsets present. Flag a cycle when its duration differs from
`1 / Hz` by more than half a 60 Hz refresh (8.33 ms), independently for each
clock. This includes short and long cycles and deliberately delayed trials.

| Estimate | Camera violations detected out of 1,446 | Missed | False alarms out of 1,990 |
|---|---:|---:|---:|
| PTB StimSecs | 1,195 | 251 | 230 |
| Core Video aligned | 1,305 | 141 | 118 |

These are cycle classifications on one setup. They do not measure detection
of every dropped physical frame. The camera sampled about every 4.17 ms and
we paired the clocks using a fitted offset. Absolute onset and EEG latency
remain unverified. A stable predicted refresh sequence cannot identify which
buffer reached the screen.

## Local measurements and migration evidence

The [evidence register](evidence/README.md) maps the published bench summaries
to their original local runs. Recordings and raw traces are held separately.

- [Initial 24 trials](evidence/RCT1-60Hz.csv)
  compare blocking and immediate preview in both orders.
- [48 subsequent trials](evidence/RCT1-displays.csv)
  cover the two laptop modes, preview controls and delay sweep. The camera
  detected 2,845 of 2,849 requested icon onsets and 2,679 patch pulses.
  The largest difference between the reported camera and matched TE trial
  rates was 0.044 Hz. Both methods detected substantial deviations from the
  requested frequency. Agreement on mean rate alone cannot qualify a trial.
- [Compatibility plan](task-compatibility.md) and
  [task checks](evidence/task_checks.csv) cover the
  unchanged-task comparison, targeted changes and downstream equivalence.

## Qualification and next experiments

The [preflight](../teCheckPresentation.m) and [external diagnostics](../tests/preview_timing.md)
provide evidence. No study-wide thresholds are enforced at startup.

1. **Commission each configuration.** Record engine, task, PTB, hardware,
   OS, refresh modes, scaling and preview settings. Define tolerances for
   interval error, latency, phase and missed exposures before testing.
   Check frame identity and actual stimuli optically. Measure triggers or
   audio separately where required. Requalify after relevant changes.
2. **Check each session.** Run strict PTB checks and a representative
   rendering benchmark. Compare the setup with its qualification record.
   Flag unverified configurations and stop timing-critical acquisition on
   failure. The relaxed sync settings in these diagnostic runs cannot qualify
   a setup. Monitor drift, short and long intervals and preview costs during
   acquisition. Preserve the evidence even when a trial fails.
3. **Compare one change at a time.** Repeat the deployed baseline, then
   evaluate scheduled PTB flips with independent clock logging. Include a
   fixed sequence, a gaze-contingent response and deliberate stalls. Compare
   normal and suppressed preview work, first use and repeat runs. Check
   latency tails and false negatives as well as mean rate.
4. **Revisit the backend only on measured benefit.** If the tested PTB
   path fails the agreed limits, compare a compatible PsychMetal build or
   another platform using the same optical tests. Require preserved task
   outputs and acceptable input latency before adopting an alternative.
