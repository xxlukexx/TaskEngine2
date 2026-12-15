# Using the v1 timing diagnostics

The default PTB presenter keeps the existing TE time and local VBL return
values. On Metal, [ordinary refreshes can return predictions](async-metal.md).
Sections below dated before the async comparison describe historical builds. Existing tasks continue to request the next available refresh.
Starting a recording alone does not enable scheduling or change the
light-patch duration. Keep software evidence separate from optical validation.

## Before a run

Open the presenter window first. Use a new output folder for every attempt.
Choose the intended refresh rate from the study configuration. Do not derive
it from the observed loop rate. Request strict PTB synchronisation in a lab.
The examples assume an already open window, no active trial and a single monitor.

```matlab
hz = 60;
check = teCheckPresentation(pres, hz, fullfile(folder,'check.mat'), 300);
disp(check)
```

[The preflight](../teCheckPresentation.m) presents a static background and
measures 300 scheduled updates, including first use. It does not load a
representative task. Run the actual battery separately. The check uses the
normal input and event paths, so run it before starting a participant session.
Do not arm a hardware trigger or queue any stimulus before the check.

- **unqualified** indicates skipped sync checks, invalid VBL estimates or
  incomplete evidence such as no frames.
- **review** signals deadline errors or suspicious or unavailable clock data.
- **unverified** means the software checks found no such failure. It cannot
  establish physical presentation. Never infer a lab pass from this label.

Review the PTB transcript for failed checks even if sync tests were requested.
Set rejection criteria and optical validation requirements per study. The
preflight never overrides those criteria and does not block legacy sessions.

## Recording and scheduling

```matlab
file = fullfile(folder,'presentation.mat');
pres.StartTiming(hz, file)
% Start the session and use ExecuteList as usual.
% EndSession saves the sidecar after the normal tracker file.
% For a standalone test, call pres.StopTiming() explicitly.
```

Use [tePresentationClock](../tePresentationClock.m) only for a continuous
sequence. The example starts after a blank reference flip. Use an existing
anchor when the protocol does not allow an additional blank.

```matlab
[~, localVBL] = pres.RefreshDisplay;
clock = pres.PresentationClock;
clock.BeginSequence(localVBL)
finish = onCleanup(@() clock.EndSequence());
for k = 1:numel(images)
    pres.DrawStim(images{k})
    pres.RefreshDisplay;
end
clear finish
```

The anchor is in GetSecs seconds. Each target follows the original grid.
The PTB request is half a refresh before the target. After a late VBL the
clock advances to the following opportunity. It never drops or duplicates a
task draw. A task may explicitly choose its own phase from clock.NextIndex
or clock.NextFlip(). A task that counts calls still counts calls, even when
scheduled. Stop the sequence before a pause, fixation, or operator prompt.
A sequence is not automatically ended at each trial boundary.

The preview budget applies only to scheduled flips. The initial cost estimate
is 3 ms, plus 2 ms reserve, both configurable in seconds. A longer preview
submission raises the estimate, which decays by 5 percent per scheduled call.
These are diagnostic defaults. Timing still depends on the graphics driver.
A skipped preview suppresses its composition and flip. Some shared drawing
and housekeeping remain. Eye sampling, movie updates and markers retain their
ordinary semantics, including gofast and noKeyUpdate. A blocking preview
can still stall. Use immediate mode for the first performance comparison.

Use `pres.LightPatchOn(2)` for two participant flip requests, beginning at
the next flip. A long frame can hold the patch longer. Without an argument
the existing wall-time timeout remains in effect.

## Optional Core Video recorder

Compile [teMacRefresh.c](../teMacRefresh.c) outside Git on the Mac with the
same architecture as MATLAB. The development launcher checks for the MEX
in the te-timing directory under the native build. Build there or explicitly
add a different output folder to the MATLAB session path.

```sh
mkdir -p "$HOME/codex/ptb-native/te-timing"
cd "$HOME/codex/ptb-native/te-timing"
/Applications/MATLAB_R2026a.app/bin/mex "$HOME/codex/TaskEngine2-dev/teMacRefresh.c" \
  LDFLAGS='$LDFLAGS -framework CoreVideo -framework CoreGraphics -framework CoreFoundation'
```

`displays = teMacRefresh('list')` gives Core Graphics ID, built-in flag,
width, height and nominal Hz. With multiple displays identify the participant
display independently and supply its ID as the third StartTiming or fifth
teCheckPresentation argument. A PTB screen number is not a Core Graphics ID.
The helper never changes the mode. Without a unique or explicitly selected
display, a native module or a successful start, the presenter retains PTB
timing and records the reason. The callback buffer grows in blocks of two
million predictions. If allocation fails, subsequent callbacks are counted
as overflow and the existing samples are retained. No clock correction
is applied to measurements or presentation automatically.

## Interpreting results

```matlab
[summary, frames, events, quality] = teReviewTiming(file);
```

[The review](../teReviewTiming.m) groups contiguous owner runs by task and
trial ID. Unscheduled flips have no inferred deadline. TargetIndex counts
refresh opportunities within a sequence. Presentation counts actual TE calls.
A negative SubmitMarginMs means submission finished after the target.
LateIntervals and Early use half a refresh around the target, independent of
PTB Missed. These are software estimates. BudgetSkipped only counts budget
decisions, excluding capped and explicitly disabled previews.

Fields ending in TE use teGetSecs seconds. Other absolute timestamps use
GetSecs seconds. ReplaySampleTE is the most recent simulated observation
available at entry, DeliveredSampleTE is the latest after polling. Neither
establishes which sample caused a response. EventTE is the supplied marker
time, and DispatchSecs and ReturnSecs bound the relay call. An untargeted
SendEvent records one broadcast. SendRegisteredEvent records each relay.
Only exact, unique returned timestamps in the same trial receive a frame link.
Absent or failed deliveries cannot be inferred from these call boundaries.

Only pass the optional alignment allowance after independent calibration.
The historical 1.6 ms rule also matched relative intervals in the
[external M1 Pro recordings](#external-monitor-on-15-december-2026). Its
absolute phase is still unknown. The predictor leaves
out-of-range queries and inconsistent refresh intervals missing. Review the
raw callback and stimulus times before drawing conclusions. Sidecars are
in memory until saved. A hard native crash can lose the recording. Tracker
saving and trial recovery remain separate.


## Repeating the internal tests

Use the [native development setup](native-development.md) and one display.
All folders below must be new, outside the checkout and away from study data.
Use private copies of task materials. These tests include flicker. Arrange for
the screen to be unattended and avoid concurrent work on the display.

- Run [manual_scheduled_timing](../tests/manual_scheduled_timing.m) with a
  new output folder. It checks the separate preflight, an intentionally late
  submission, two patch calls, preview suppression and a deferred event.
  [manual_pacing_comparison](../tests/manual_pacing_comparison.m) takes a
  folder and the intended Hz. It repeats 120 calls in each condition three
  times. For default calls, only cadence comparisons have meaning. There is
  no deadline test without a target.
- [manual_timing_tasks](../tests/manual_timing_tasks.m) takes the shared
  task source directory, the master tasks directory with materials, a new
  output folder and a mode. Use the same MATLAB version, panel and PTB.
  For the original presenter put only this fixture and
  [teTimingProbe](../tests/teTimingProbe.m) on the path from the new version.
  Run reference on the original and monitor on the candidate. These modes
  use image, vis_ss, face_ssvep, fasterp and ns_cont, with fixed trial inputs
  and a simulated participant following AOIs. They exercise specific trial
  variants, including a checkerboard for fasterp. They do not cover every list.
- Run scheduled and delayed separately for vis_ss. The test subclass anchors
  on the initial background flip and delays call 20 by 35 ms in delayed
  mode. [review_vis_ss](../tests/review_vis_ss.m) takes the timing MAT file
  and counts complete image onset cycles from buffered draws. These are PTB
  estimates. The task's own reciprocal reversal intervals measure transitions,
  twice the stimulus frequency for a symmetric on/off cycle.
- [manual_gaze_replay](../tests/manual_gaze_replay.m) takes a folder and
  optional true to record timing. It checks exact sample offsets and response
  timestamps after a delayed poll, including missing gaze and window limits.
  AOI following varies with the trial. Do not expect identical sample times
  or counts between separate runs with that policy.

Run the [staged GEN2020 replay](../tests/manual_gen2020_et.m) on a separate
private copy of the same lab tree for each attempt. Supply the intended Hz.

```matlab
manual_gen2020_et(root, quick, true, true, hz, true)
manual_gen2020_et(root, fullRun, false, false, hz)
checks = check_gen2020_et(fullRun);
comparison = compare_timing_sessions(reference, fullRun);
gap = review_gap_timing(fullRun);
```

The short run includes three video skips and two separate Tab deliveries
for speechpic, one at the prompt and one after image startup. It retains
playback call boundaries in playback.mat. The full run starts speechpic at
the prompt and keeps the original durations. Do not compare a skipped movie
with a full presentation. [compare_timing_sessions](../tests/compare_timing_sessions.m)
checks trial order, field names, classes, event payloads and trial ownership.
It writes every changed field to comparison.csv, including identifiers and
times. Review values as well as schema. A fixed-duration task that counts
flips can send a different number of markers when the loop rate changes.

[review_gap_timing](../tests/review_gap_timing.m) checks the original GAP SRT
against the two command timestamps and locates the first subsequent draws
using this task's control flow. Its reference path uses a saved frames.mat
containing the original TimingData table, one animation block per trial.
Save that table before ending the reference session. The replay shift uses
the same lateral sample criterion as check_gen2020_et. Poll end bounds an
update, including any overlay work. It is not the exact moment of an AOI hit.
A muted GStreamer launch still runs playback code.

## Internal results on 14–15 December 2026

The reference used TE at 983ae59. The candidate added timing on that base.
Both used the [native R2026a setup](native-development.md), a single built-in
panel reported at 120 Hz, immediate preview and skipped sync checks. The
two windows shared a display. All rates and delays below are software
estimates. No measurement established which image reached the screen.

### GEN2020 and other tasks

The first baseline hung at trial 31 in a GStreamer position query. Restarting
MATLAB allowed a full reference and a full recorded replay. The cause remains
open. Both used the same privately staged lab tasks, seed, list, AOI follower
and prompt rules. No scheduling was imposed on these tasks.

| Measure | Reference | Recording enabled |
|---|---:|---:|
| Planned trials completed without skips | 90 | 90 |
| Event payloads in matching order and ownership | 613 | 613 |
| Valid GAP trials with correct shift side | 60 | 60 |
| Search first looks matching stored AOI data | 16 | 16 |
| Median GAP SRT, ms | 267.4 | 268.9 |
| Median lateral shift from peripheral command, ms | 223.8 | 223.1 |
| Median reward command to estimated flip, ms | 176.0 | 176.8 |
| Animated calls | 84,165 | 84,142 |
| Median / 99th percentile interval within animation, ms | 8.02 / 14.00 | 7.88 / 13.95 |
| Logged movie frame entries | 34,626 | 34,629 |
| Simulated gaze samples | 94,621 | 94,501 |

The 90 saved rows matched on schema, trial order and non-time decisions.
Differences concerned identifiers, timestamps and timing measurements. Both
lab copies retained the known 16 inconsistent no-look flags. Timing recorded
84,940 calls, including 798 outside animation. All 613 logged event times
were present. Only 120 were exact flip matches. Core Video supplied 94,737
predictions without a detected gap or overflow. With no scheduled targets
there is no count of missed deadlines.

The median shift-to-update-end interval was 6.5 ms, shift to reward command
46.2 ms and shift to reward flip 222.6 ms. In a separate short trial the
muted reward PlayStim call alone took 172.1 ms before the draw. Keep the
existing SRT as a command interval. Investigate the audio path separately
before changing the task or interpreting SRT as visual feedback latency.

Additional tests used TaskEngineTasks at 17aa17f. The short shared task
comparison preserved all five trial schemas. Only vis_ss differed in event
order or count, with nine fewer markers in the slower run. The nested and
short GEN2020 checks retained nine rows and 41 events. The food preference
reaction-time payload changed from 200.5 to 202.9 ms. The saved probe objects
both identified probe_left.png and both responses were correct. Both fixed
replay variants passed. Ten staged auditory cases passed using a private
copy of the auditory test with recording enabled and a simulated EEG relay.
No speaker or physical trigger timing was measured.

### First use and pacing

The first static preflight flagged 50 of 60 targets outside half a refresh.
Only one submission completed after target. PTB reported long waits even
when preview was suppressed and the native callback cadence remained steady.
The following 120-target check flagged the deliberate stall and advanced
from target 40 to 45. Across three later 120-call blank runs per condition,
scheduled calls had four violations with budgeted preview and one with
preview disabled. Unscheduled calls had 44 long intervals with preview and
57 without. Long means over 1.5 refreshes. A long interval and a late target
are distinct measurements. Do not average away a failing first run.

In the five-task comparison the requested 15 Hz icon yielded 15.00 Hz in
the reference and 12.78 Hz with recording. The latter began with four
108–142 ms cycles. [Nine fresh-window tests](../tests/manual_flicker_comparison.m)
on the candidate found similar first-use costs with logging off and on.

| Mode | Runs | Whole-trial Hz | Longest cycle, ms |
|---|---:|---:|---:|
| Unscheduled, recording off | 3 | 14.31–14.43 | 141–151 |
| Unscheduled, recording on | 3 | 14.31–14.36 | 151–157 |
| Scheduled | 2 | 14.71–14.74 | 101–109 |
| Scheduled with 35 ms stall | 1 | 14.53 | 99 |

The first cycle was longest in all nine runs. The injected delay produced
a 29.8 ms target error and advanced the grid from 30 to 35. With three
consecutive presentations in each window pair, the two subsequent scheduled
trials averaged 15.02 and 15.01 Hz with no flagged targets across 485 calls.
The corresponding unscheduled means were 15.01 and 15.00 Hz, with six of
60 periods outside half a refresh. Use a fifth argument of 3 to
manual_timing_tasks to repeat only the icon. Call review_vis_ss with a
second argument of 15 to report period errors for this fixture.

Test a representative rehearsal before the first participant trial. Retain
the initial result separately. The current scheduler preserves call-count
phase semantics and cannot recover an exposure that has already been missed.
These findings do not establish the cause of historical RCT1 frequency
halving. The later external results below support keeping scheduling opt-in.

## External monitor on 15 December 2026

**Failed for timing-critical use.** A Pixel 9 Pro at 240 fps filmed the AOC
U34E2M at 3440 × 1440, first at 100 Hz and then at 60 Hz. The M1 Pro panel
remained at 120 Hz. PTB screen 1 corresponded to Core Graphics display 2.
The setup used macOS 26.7.3, the development changes on 983ae59, MATLAB R2026a MACA64,
the local PTB 3.0.22 build and the Vulkan presentation path. OBS was off.
The temporary mode helper also logged a display link at 60 Hz. The monitor
was restored to 100 Hz for the single-window controls.

### What the camera saw

The counter encoded a unique Gray word and an alternating parity bit in
differential pairs across the middle of the display. All 960 IDs appeared
in order in each of five recordings. Most stayed visible for two refreshes.
The table counts ordinary intervals rounded to the nearest refresh. Each
block had 240 IDs, 239 intervals and four intentional waits excluded here.

| Setup | One refresh | Two refreshes | Three or more |
|---|---:|---:|---:|
| TE 100 Hz, scheduled, both orders | 1 | 464 | 5 |
| TE 100 Hz, immediate, both orders | 0 | 470 | 0 |
| TE 100 Hz, preview drawing and flip off, both orders | 0 | 470 | 0 |
| TE 100 Hz, blocking preview, both orders | 0 | 467 | 3 |
| TE 60 Hz, same four conditions | 0 | 940 | 0 |
| Plain fullscreen PTB 100 Hz, TE display link on | 0 | 934 | 6 |
| Plain fullscreen PTB 100 Hz, TE display link off | 3 | 933 | 4 |

The plain test called synchronous `Screen('Flip')` with a single window.
Neither the TE compositor nor its refresh recorder was required to reproduce
the slowdown. This experiment cannot identify the cause at historical sites.

The original Arbaclofen `vis_ss_trial` ran the first six trials, with fixation
skipped, keyboard tracking, log relay, a 320 px light patch and immediate
preview. We measured the icon directly. The rate is the number of complete
onset intervals divided by elapsed time from first to last onset, including
the first cycle. All 306 optical onsets matched the counts of buffered
icon transitions and FLICKER_ONSET events within each trial.

| Requested | 60 Hz phone, trials in order | 100 Hz phone, trials in order |
|---|---:|---:|
| 15 Hz | 7.372, 7.472 | 6.236, 7.954 |
| 10 Hz | 4.962, 4.980 | 4.348, 4.722 |
| 6 Hz | 2.998, 2.999 | 2.929, 2.685 |

At 60 Hz the task used 4, 6 and 10 calls per cycle respectively. At 100 Hz
rounding each half-cycle gave 6, 10 and 16 calls. Even perfect delivery
would give 16.67, 10 and 6.25 Hz there. Extra long holds further reduced
the observed rates. PTB-derived rates differed from optical rates by less
than 0.004 Hz across all 12 trials. The task also logs reversal statistics.
Count successive image onsets when checking the intended flicker rate.

### How to use the timestamps

* Use PTB StimSecs for relative timing here. VBLSecs matched it for all
  measured transitions. Keep the raw times. The task's FLICKER_ONSET event
  was stamped after the flip, a median 7.2–7.3 ms later than FlipTE.
* Use Core Video OutputSecs as a refresh grid. All 14,266 samples in the
  six paired runs were ordered with zero gaps and zero short intervals.
  Median spacing was 10.002 or 16.674 ms. Callbacks arrived ahead of the
  predicted output. Neither the callback nor the prediction identifies
  the image presented.
* The pre-existing rule in [teEstimateRefresh](../teEstimateRefresh.m)
  selected the first output at or after StimSecs minus 1.6 ms. For all
  4,146 coded frames and icon onsets this selected the same output as the
  last tick by the time the synchronous flip returned. PTB and the matched
  ticks were within 0.082 ms of one another. Treat them as correlated.
  A zero allowance can move a near-exact match to the following tick.
* This PTB build warned that AsyncFlipBegin fell back to synchronous Flip.
  SubmittedSecs then includes the wait. Never apply the return-time rule
  to an asynchronous submission. A delayed return could also cross a tick.
  The Vulkan backend reported disabled startup calibration despite strict
  settings and timestamp timeouts around startup and the first trial.
  Keep those warnings. The first unencoded background flips are outside
  the optical comparison.

Absolute interval differences from the Pixel, including all 64 deliberate
waits in the paired counter recordings, cover 3,824 within-block counter
intervals and 294 within-trial icon cycles. The half-refresh threshold is
5 ms at 100 Hz and 8.33 ms at 60 Hz.

| Estimate | Median ms | 95th percentile ms | Maximum ms | Over half a refresh |
|---|---:|---:|---:|---:|
| Raw PTB | 0.392 | 0.849 | 2.818 | 0 / 4118 |
| Matched output, 1.6 ms allowance | 0.392 | 0.847 | 2.818 | 0 / 4118 |
| Next output, zero allowance | 0.436 | 16.429 | 18.872 | 566 / 4118 |

We used camera presentation times divided by eight, interpolating the
parity contrast zero crossing or sustained icon luminance rise. The median
camera sample spacing was 4.17 ms. Using the first readable sample instead
gave a worst PTB difference of 4.36 ms. No clock offset or drift was fitted.
Interpolation cannot establish sub-millisecond optical accuracy. The
devices lacked a shared time origin. A constant one-frame lag would be
invisible. Absolute stimulus onset and EEG trigger offsets remain untested.

The scheduled blocks flagged 719 of 720 targets and skipped all 720 preview
updates. Both unscheduled task runs reported zero targets, zero violations
and an unverified status. Check cadence and task cycles even with that
result. Repeat with an optical reference after changing the PTB path, Mac,
monitor or mode. Revalidate once delivery reaches one frame per refresh.

The local evidence folder `CVPixel1797336634121` contains `compare.py`,
`comparison.csv`, `frequencies.csv` and per-run video, timing and interval
files. The two TE runs at 100 Hz are CVcal and CVrev, followed by CVtask
(100 Hz), CVsixty (60 Hz), CVcount60, CVbare and CVnoLink. Raw files stay
outside Git.

### Where the second refresh goes

The plain PTB driver trace in `trace1797338356054` used 100 immediate
flips per block on the same 100 Hz display. With tracing off, on and off
again the median interval was 20.004 ms. The middle block gave 99 adjacent
pairs. Relative to the previous PTB onset, the next Flip started at a
median 0.734 ms and vkQueuePresentKHR had returned by 1.011 ms. All 99
were queued within 1.95 ms. PTB reported 97 two-refresh intervals and
two three-refresh intervals. Median queue-to-onset time was 18.995 ms.
The call returned a median 0.683 ms after the reported onset.

The Apple Silicon path in PsychVulkan.m asks PsychVulkanCore for a
presentation timestamp on a normal flip. The native code waits for the
record of that presentation before the caller can start the next frame.
Queue acceptance does not establish GPU completion or eligibility for
the next scanout. These measurements localise the delay to the queued
presentation path. They cannot separate MoltenVK, Metal, WindowServer
and display scheduling.

Two further Pixel recordings used the same window throughout each run.
Each block presented 240 IDs with no deliberate stalls. All IDs appeared
in order. The first and last blocks used the normal blocking call.
In `CVflag1797338479970` only the dontsync argument of Screen('Flip')
changed from 0 to 1 in the middle two blocks. In `CVqueue1797338411699`
those blocks also attempted one submission per measured refresh.

| Pixel rate in images/s | Blocking | No wait | No wait | Blocking |
|---|---:|---:|---:|---:|
| Flag only | 50.01 | 99.69 | 94.94 | 50.01 |
| Additional host pacing | 49.70 | 97.66 | 93.09 | 50.01 |

With the flag alone, all 478 blocking intervals spanned two refreshes.
Without waiting for a timestamp, 464 intervals spanned one refresh and
14 spanned two. PTB returned zeros for onset. Overlapping requests
largely recovered throughput but lost per-frame timing feedback. This
is a diagnostic control. Keep it out of participant sessions.

### Direct Metal presentation

On 15 December the same M1 Pro, external AOC at 100 Hz and Pixel at
240 fps were used to test a standalone Objective-C++ program, then
the [MATLAB client and Metal host](../tests/metal/README.md). No PTB
window, live preview or OBS was running. The native host took control
of the external screen. Each command carried an optical frame number.
The host attached a callback to the corresponding Metal drawable and
recorded its presentedTime separately from callback arrival. Core Video
recorded predicted refreshes in parallel. All of these runs kept display
synchronisation enabled. The host used three drawables and queued the
next image as soon as a drawable became available.

| Recording in CVPixel1797336634121 | Laptop desktop | Counter IDs read | Double intervals, native / phone |
|---|---|---:|---:|
| MetalOne1797339045252 | Visible | 960 / 960 | 8 / 8 |
| MetalCover1797339201958 | Covered | 960 / 960 | 0 / 0 |
| MetalMex1797339401040 | Covered | 959 / 960 | 0 / 0 observed |
| MetalMixed1797339465011 | Covered | 960 / 960 | 1 / 1 |
| MetalLong1797339586090 | Covered | 6000 / 6000 | 3 / 3 |

Covering the laptop means a static black window on the internal 120 Hz
panel. It is a candidate mitigation. Two shorter software-only trials
with a cover still missed one interval apiece. A test at 50 Hz internally
with the desktop visible had 18 long intervals in 599. The cause of the
remaining misses is open. An exploratory CAMetalDisplayLink version had
missing timestamps. Using presentAtTime on those supplied drawables raised
an exception and ended that test process. The packaged host uses a
CAMetalLayer directly.

In the first MEX recording, ID 1 did not meet the original decoder's
contrast threshold. IDs 2–960 were in order. The mixed recording showed
the long interval before ID 673. It then showed a flattened 512 px
Arbaclofen icon alternating with blank every five frames for 100 cycles.
At three luminance thresholds the phone counted all 100 onsets and
measured 9.997 Hz, compared with 9.998 Hz from Metal. This exercise used
one image from the study, without calling the original task or TE.

The minute-long MEX run returned 6,000 positive display times. The phone
measured 99.933 images/s and Metal measured 99.932. Both found 5,996
single intervals and three double intervals, ending at IDs 111, 1089 and
3194. The Core Video grid stayed regular. Median and 95th percentile
absolute interval differences were 0.30 and 0.69 ms with interpolated
optical edges, and 1.67 and 2.53 ms with first readable samples. Neither
method produced an error above half a refresh. The camera sample spacing
reached 8.26 ms once or more, but every ID was readable.

Median commit-to-display time was 28.6 ms in the short MEX run and 38.5 ms
in the long one. Median callback delay after reported display was 0.79 ms
in the long run. Polling from MATLAB can add further delay. A recorded
timestamp cannot retroactively deliver a physical trigger. Test shorter
queues, the live preview, real task output and end-to-end input latency
before considering this path for acquisition. Repeat optical checks on
each target configuration. Absolute stimulus timing remains unmeasured.

### Operator screen comparison

On 15 December an isolated version of the Metal host displayed the same
700 counter frames in each of 16 runs. The laptop stayed at nominal 120 Hz.
The external AOC stayed at 100 Hz. Each condition occupied each position
once across four groups of four. Runs used a new pair of windows as needed.
The plain background was an opaque black window over the built-in desktop.
The optional preview drew the latest confirmed counter on a separate Metal
queue in an 860 × 360 point window. It never held up the external drawing
loop waiting for preview presentation. It was a bench preview without TE
controls, gaze overlays or interaction. No OBS recording was running.

| Laptop background | Preview | Long intervals by run | Total / 2796 | External images/s |
|---|---|---|---:|---:|
| Plain | Off | 0, 1, 1, 0 | 2 | 99.91 |
| Desktop | Off | 12, 8, 13, 10 | 43 | 98.47 |
| Plain | 30 Hz | 4, 4, 1, 0 | 9 | 99.66 |
| Desktop | 30 Hz | 2, 12, 13, 24 | 51 | 98.19 |

All long intervals exceeded 15 ms and lasted two refreshes. The Core Video
grid had no gaps. The preview delivered 29.96–30.05 updates/s. The median
delay from reported external presentation to the corresponding preview
image was 25.7 ms on the plain background and 28.3 ms over the desktop.
The background effect was clearer than the incremental cost of a preview.
This test did not identify a specific desktop app or demonstrate the cause
of the separate PTB half-rate behaviour.

The raw runs and experimental sources are under
`CVPixel1797336634121/operator1797339877755/Preview301797339968065`
and its parent. These are Metal timestamp measurements. Neither the
packaged MEX nor the default TE preview was modified.

In a separate 2,400-frame run with the plain background and live 30 Hz
preview (`CVPixel1797336634121/OpLive1797340120336`), the Pixel decoded
all IDs in order at 99.79 images/s. The Pixel and Metal both detected
double intervals before IDs 421, 490, 599, 1028 and 2380. No other
interval exceeded 15 ms. This verifies the external display for this
test only. The camera did not measure the laptop preview latency.

### Checking direct display on the M1 Pro

On 15 December we checked how macOS presented the external Metal window.
Apple documents the [window requirements](https://developer.apple.com/documentation/metal/managing-your-game-window-for-metal-in-macos)
and the [Metal HUD indicator](https://developer.apple.com/documentation/xcode/understanding-metal-performance-hud-metrics).
The bench host already used an opaque, borderless window covering the
external screen, a BGRA8 opaque Metal layer and synchronised drawables.
We added one line to the external window before attaching the layer.

```objc
w.backgroundColor = NSColor.blackColor;
```

The Pixel photographed the Metal HUD reporting Composited with the default
window background and Direct with explicit black. We observed the change
in the standalone test and in the bench MEX with the laptop desktop and
30 Hz preview visible. The black behind the external drawable is separate
from covering the laptop desktop. The stimulus shader was unchanged.
We did not disable WindowServer or alter system defaults.

The HUD was off for the following 16 trials, so these are comparisons
between configurations. We do not know the display path on every frame.
The order balanced all four combinations across positions. Each trial
requested 600 numbered images. The laptop preview stayed live throughout.
The delay is from CPU commit to the Metal drawable's reported presentation.
It excludes application work and panel response.

| Laptop background | External window | Median delay ms | Double intervals / 2396 | Images/s |
|---|---|---:|---:|---:|
| Desktop | Default | 34.71 | 58 | 97.62 |
| Desktop | Explicit black | 19.20 | 58 | 97.62 |
| Plain | Default | 38.43 | 15 | 99.36 |
| Plain | Explicit black | 19.06 | 19 | 99.20 |

All four explicit-black runs in each laptop condition had shorter median
delays than any default run in that condition. The data give no evidence
that switching the external window background alone prevents repeats.
The live preview ran at 29.96–30.04 Hz. The default with desktop had
6, 10, 36 and 6 double intervals. The matching total in the explicit
black condition does not imply identical behaviour from run to run.

The local evidence folder is `CVPixel1797336634121/direct1797340478897`.
See `DirectPanel1797340524851/results.csv`, `report.txt` and the
`defaultOpen` and `solidOpen` HUD photos. A separate attempt to use AppKit
native fullscreen landed on the internal display, so it was excluded.
The successful tests used the borderless external window. The installed
PTB Cocoa glue already specifies opaque black for its standard opaque
window. This experiment did not change PTB or the shipped presenter.

The Pixel read all 1,800 IDs in `DirectOpt1797340657730` with explicit
black behind the external drawable and a 30 Hz preview on an otherwise
plain laptop display. The phone measured 98.94 images/s and confirmed
all 19 double intervals at the exact IDs reported by Metal. The first
ten occurred every ten physical refreshes, from IDs 770 to 851. This
burst repeated about every 100 ms. Check preview phase and update rate
before attributing the burst to a specific process.

## Desktop GPU activity and flicker phase

On 15 December 2026 the M1 Pro drove a 3440 × 1440 external display at
100 Hz with an explicit black window background. The internal panel stayed
at 120 Hz with the ordinary desktop and a 30 Hz operator preview. OBS was
off. The standalone Metal host preloaded one RCT1 image and dark frames.
It placed successive half-cycle boundaries on their nearest 100 Hz refresh.
These were bench stimuli. The RCT1 trial code, EEG triggers, gaze logic
and trial output were outside this test.

### Background applications

In `gpuStudy1797340977283/VSSR1797341127960`, 16 counterbalanced runs each
contained 3 seconds at each of 6, 10 and 15 Hz with dark gaps. All ran
by frame count. The table counts Metal presentation intervals over 15 ms.
Each cell with or without logging covers four runs and 4,396 intervals.

| Apple Preview app | Logger on | Logger off | All long intervals | Images/s |
| --- | ---: | ---: | ---: | ---: |
| Open in background | 89 | 97 | 186 / 8,792 | 97.91 |
| Temporarily hidden | 17 | 69 | 86 / 8,792 | 99.01 |

The [optional GPU logger](../tests/metal/README.md#optional-gpu-diagnostics)
observed Apple Preview submissions about every 100 ms in all four logged
background runs and none while hidden. Median observed WindowServer
submissions fell from 37.7 to 30.0 per second. The operator preview
continued at 30 Hz. No Core Video output interval exceeded 15 ms.
The logger samples existing clients and can miss submissions. Counts
measure activity, not a compositor frame rate. The runs varied widely
and some submissions followed the delay. Neither individual misses nor
the earlier PTB half-rate behaviour can be attributed to Preview from this.
Preview was restored to its original background state after testing.

### Phone check of a phase correction prototype

Two separate 240 fps Pixel recordings used 10 seconds per frequency,
Apple Preview hidden and GPU logging off. The correction prototype
estimated elapsed refreshes from confirmed Metal presentation times
and the Core Video period. It advanced future waveform slots after
repeats. It retained the original schedule and logged the selected
slot for each submission. This can shorten pulses or omit a state.
Do not apply it to arbitrary task frames, events or gaze decisions.

| Target | Frame count, phone Hz | Corrected, phone Hz | Corrected phone p95 absolute onset error |
| ---: | ---: | ---: | ---: |
| 6 | 5.998 | 6.004 | 7.4 ms |
| 10 | 9.821 | 9.999 | 1.7 ms |
| 15 | 14.826 | 15.003 | 11.6 ms |

The Pixel saw 60, 100 and 150 rising edges in each take at 55%, 60%
and 65% of local contrast. Rates use the first and last rising edges
at 60%. Error is relative to the first detected edge plus whole ideal
cycles. This includes camera and panel response. After removing one
median clock offset per block, the 95th percentile absolute difference
between Metal and phone onsets was at most 2.8 ms across the six blocks.
This checks relative timing only. It cannot determine absolute latency.

The frame-count take (`CountPhone1797341552221`) had 34 long intervals
out of 3,199 and averaged 98.93 images/s. The corrected take
(`PhasePhone1797341463583`) had 31 and averaged 99.02. The distribution
of holds differed, with 18 versus 4 in the 10 Hz blocks and 13 versus
15 at 15 Hz. As a check, indexing the corrected 15 Hz Metal trace by
frame count from the same first onset predicts 14.779 Hz. With correction
the actual Metal rate was 15.002 Hz. Individual on and off states still
spanned 20–40 ms at 15 Hz. Compare duty cycle and phase alongside average
frequency. One take per mode does not establish reliability across setups.

The experimental sources, recordings and analysis live outside Git under
`CVPixel1797336634121`. Use `measureHz.py` on each capture folder after
`imageBand.py`. Retest with the real trial, operator interaction and
event recording on a clean desktop before considering a full-screen
operator window. Keep GPU polling off in production.

## Metal inside Task Engine

On 15 December 2026 we tested [live Metal presentation](../tests/metal/README.md#te-integration)
through native MATLAB R2026a and TE on the M1 Pro. The external screen was
3440 × 1440 at 100 Hz. The ordinary 120 Hz laptop desktop and immediate TE
preview remained visible. Preview requests during animation were capped at
30 Hz. We used the existing account with OBS off and no GPU observer.
The original task files stayed unchanged. Results below are from local
folders under `CVPixel1797336634121` on the test machines.

### RCT1 visual steady state

The Arbaclofen block used six five-second trials with the study images,
15 cm rectangle, keyboard tracker, skipped fixation and log relay. Both
paths used TE composition, a 320 px light patch and the same stimulus
order. Ordinary RefreshDisplay waited for each confirmed presentation.
The queued trial prepared three composites and sent a full waveform to
the native host. It used two nominal refresh slots for the 15 ms light
patch, logged the selected slot and advanced future phase after holds.

| Target Hz | Original loop, Pixel Hz | Queued, Pixel Hz across four trials | Queued onsets |
| ---: | ---: | ---: | ---: |
| 6 | 3.118–3.124 | 6.001–6.003 | 120 / 120 |
| 10 | 4.946–5.005 | 9.996–9.999 | 200 / 200 |
| 15 | 7.550–8.333 | 15.001–15.008 | 300 / 300 |

The camera measured the icon itself. Rates use the first and last rising
edges. The independent patch counts agreed at three thresholds. The icon
counts agreed at four thresholds. See `TECount1797342883319`,
`TEQueued1797343091622` and `TERepeat1797343388972`. The standalone
analysis files are `extractTE.py` and `rctRates.py`. The 240 fps Pixel
timestamps use the recording's eightfold slow motion factor. The largest
within-trial 95th percentile absolute onset error relative to an ideal
rhythm anchored at the first optical onset was 6.9 ms. The worst single
error was 14.9 ms. The largest 95th percentile absolute phone versus
Metal difference after removing one median offset per trial was 1.6 ms.
These are relative measures. There was no common optical clock.

The two queued runs had 16 and 10 double intervals respectively in 3,000
intervals each. The 15 Hz image exposures ranged from 20 to 50 ms by Metal.
The six trial schemas, order and all fields other than timing matched
the original in both runs. Duration was 5.001–5.011 s to the first final
blank. The legacy actual_fs_mu and acutal_fs_sd fields describe reciprocal
reversal intervals, so they cannot be interpreted as full-cycle rates.
All 632 stimulus markers per run linked to an exact timing row. The three
fixation-skip events were separate. Logging used the confirmed timestamp.
For rising edges the actual dispatch was later by 1.32 ms median and up
to 7.65 ms. This test did not deliver or verify physical EEG triggers.

Retain earlier unsuccessful attempts. `TEPhase1797342960774` lost the
first timestamp during asset loading. The host now redraws the idle
background before the first request as well as the last image between
requests. `TEWave1797342990654` ran the original loop again when teTask
prepended its folder. The harness now binds and verifies the trial after
registration. Only the two verified queued runs above count as tests of
the revised loop.

### Gaze and audio

The Pixel read all 480 Gray IDs including the replay-side bit in
`TEGaze1797342836801`. The 95th percentile absolute phone versus Metal
interval error was 3.33 ms using the first readable sample. A 120 Hz
replay switched sides every 17 samples. Ordinary polling gave a 46.0 ms
median and 59.5 ms p95 from a scheduled change to the first confirmed
response. Polling again before drawing gave 27.6 and 37.6 ms. The latter
block took 19.1 ms median from RefreshDisplay entry to presentation.
These compare 34 and 33 observed changes in fixed order. No physical
tracker, absolute panel latency or participant response was measured.

In the master GAP overlap trial, the first lateral replay sample preceded
the first reward frame by 189.6 ms. Five more GAP trials in
`GapMetal1797343239695` used the same task code with [PlayStim timing](../tests/teMasterTimingProbe.m).
The [review](../tests/metal/reviewMetalGap.m) measured medians of 67.7 ms
from first lateral sample to reward marker, 100.4 ms in the GStreamer
PlayStim call, 24.7 ms from RefreshDisplay entry to display, and 195.2 ms
overall. Medians are calculated separately. The first lateral sample
precedes the AOI dwell decision. The playback call duration does not
measure audible onset. Test a prepared audio path before changing the
order of audio, event and visual operations.

### Shared battery

`MetalBattery1797342547608` returned 6,735 positive display timestamps
including setup checks. Synchronous throughput was about 50 updates/s.
The idle redraws are excluded. After setup, 43 entries ran in one session.
There were 34 recorded, three review, one helper and five failed entries.
All 48 statuses and trial row counts matched the earlier internal 120 Hz
`TEBatteryGST1281797298629996` run, including four exclusions and one
directory without source. The same five failures were ns_pip_local_lang,
ph2_mmn, popout, singing and vissearch2. The final zero-failure assertion
therefore failed. PTB windows and PortAudio devices were closed.

Compared with the internal run, ms had nine events versus 12 (fewer bounce
markers), and vis_ss had 52 versus 93. The latter delivered 8.25 Hz for a
15 Hz target. The display and refresh rate also changed between these
battery runs. This comparison alone cannot assign cause. The original
failed pilot `MetalBattery1797342433937` had an invalid display time after
a pause, invalidating subsequent trials. A native backend fault now stops
the battery. These results do not qualify Metal for general acquisition.

## Gaze latency profile

On 15 December 2026 the M1 Pro ran the [gaze tests](../tests/metal/README.md#gaze-profiling)
from native MATLAB with a 100 Hz external display and a 120 Hz laptop panel.
Replay scheduled a side change every 17 samples at 120 Hz. Response starts
at the first sample on the new side and ends at Metal's reported presentation
of the first matching draw. Sample age starts at the latest sample used for
that draw. Neither includes real tracker latency, fixation criteria, panel
response or independent optical verification.

GazeStages1797344195030 recorded 16 counterbalanced blocks of 240 frames.
All 529 side changes were observed. Every TE frame matched the native record.
Preview used immediate flips capped at 30 Hz. With updates suppressed the
preview window remained open.

| Poll | Preview updates | Changes | Median response (ms) | 95th (ms) | Median sample age (ms) | Updates/s |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Ordinary | Yes | 133 | 44.73 | 54.67 | 39.55 | 49.76 |
| Fresh | Yes | 132 | 28.97 | 38.53 | 23.58 | 49.96 |
| Ordinary | No | 132 | 45.40 | 54.20 | 39.24 | 49.78 |
| Fresh | No | 132 | 28.96 | 38.58 | 23.70 | 49.94 |

With preview, the change waited a median 9.5 ms for ordinary polling or
9.8 ms for fresh polling. Across all frames the interval from storing gaze
to the decision fell from 15.84 to 0.02 ms. The normal loop collects a sample
during the previous refresh and uses it on the next iteration. The extra
poll just before deciding took 0.012 ms with replay. Check real tracker
cost and preserve sample delivery and AOI semantics before adopting it.

The fresh path took 19.26 ms from poll to reported display. Median stages
were 1.02 ms for decision and TE drawing, 2.58 ms for OpenGL readback
(including pending drawing), 1.72 ms for upload, 0.67 ms for remaining
handoff and submission, 0.30 ms for Metal GPU execution and 12.86 ms from
GPU completion to presentation. Medians need not sum. Preview work overlaps
that path. The last interval cannot identify a particular compositor cause.
Across modes, 15 of 3,824 within-block intervals exceeded 25 ms.

GazeControl1797344704880 retained MATLAB tracing with native profiling
disabled. In 1,600 draws with preview the ordinary and fresh medians were
45.19 and 28.62 ms. In five GAP trials from GapMetal1797343239695, 583
intervals had stimuli buffered on both frames and no overlap with a recorded
play call. Median refresh entry to display was 18.80 ms, including 12.11 ms
after commit. This checks the display path only.

PhaseSweep1797344351471 selected two cached TE images with fresh gaze.
Waiting for each result still gave 29.37 ms median over 960 selections.
All 800 further requests spaced 0–9 ms from the preceding display reached
the screen two refreshes later according to Metal. Submitting earlier
mostly extended the wait after GPU work finished.

ShallowSweep1797344468653 compared 2,880 cached selections in 16 blocks
without ongoing drawing, preview, audio or keyboard work. Late polling
targeted 7 ms after the latest confirmed display. With one pending frame,
MATLAB submitted the current selection before collecting the preceding one.

| Pending | Poll | Changes | Median response (ms) | 95th (ms) | Updates/s |
| --- | --- | ---: | ---: | ---: | ---: |
| None | Immediate | 100 | 29.40 | 39.01 | 49.85 |
| One | Immediate | 51 | 25.05 | 35.02 | 97.26 |
| None | Late | 100 | 23.00 | 32.24 | 49.82 |
| One | Late | 52 | 19.53 | 26.56 | 94.44 |

Late polling with one pending frame gave 42 double intervals out of 716,
versus 20 with immediate polling. Test against the full redraw cost before
choosing a deadline. Confirm the visible result and frame identity optically.

## Waiting for the next refresh

On 15 December 2026 the M1 Pro ran a standalone counter with the laptop
desktop visible and the external 3440 × 1440 display at 100 Hz. No MATLAB,
preview or real tracker ran in the probe. Each synchronous draw began
after the previous drawable's presentation handler ran. The probe saved
the drawable's actual reported time separately from callback time, GPU
completion, requested time and both display link predictions. Zeros and
absent callbacks are failures. No estimate filled a missing timestamp.

Local evidence is in CVPixel1797336634121/SingleRefresh1797345620151.
The first two recordings used probe.mm. The fixed-work tests used next.mm.
Each run.sh lists the conditions and ID offsets. Exclude 40 leading and
10 trailing guard submissions (code zero) per completed block. The Pixel
sampled the centre strip at 240 fps. Its independent clock checks order
and intervals, without establishing absolute latency. The HUD was off
for timing. Separate Pixel images hudCap1797345907809 and hudFull1797345920416
showed Direct for both the captured borderless window and AppKit full
screen on display 2. This does not establish the path on every frame.

Opt1797345795147 tested the following configurations with no artificial
preparation delay. The Pixel decoded all 910 synchronised IDs in order.

| Configuration | Metal updates/s | Pixel updates/s | Median start to presentation (ms) |
| --- | ---: | ---: | ---: |
| Captured, three drawables | 49.99 | 50.04 | 19.36 |
| Captured, two drawables | 51.37 | 51.41 | 19.12 |
| Display link requesting one frame | 48.84 | 48.81 | 19.35 |
| Display link requesting two frames | 49.99 | 49.97 | 19.35 |
| Native full screen | 49.82 | 49.83 | 19.35 |
| Native full screen, one-frame request | 49.49 | 49.49 | 19.37 |

The display link used the supplied drawable and plain present(). For
both [latency preferences](https://developer.apple.com/documentation/quartzcore/cametaldisplaylink/preferredframelatency)
the observed median deadline was about 9.33 ms after starting work and
the target presentation was about 19.34 ms after starting. When a prior
result was outstanding the delegate waited up to 3 ms within its deadline
then skipped the opportunity if still blocked. With sync disabled the
probe submitted 165 scored images before timing out on a missing callback.
There were 164 positive times and 116 readable IDs. A single sampled strip
cannot distinguish an omitted image from a partial or unreadable one.

More1797345937457 repeated two-drawable synchronous presentation at 57.26
and 55.96 updates/s. Single-refresh intervals occurred 83/319 and 52/239
times. The closest sustained result came from overlapping work. With
one prior presentation pending the Pixel read 320/320 IDs at 96.10/s.
With up to two pending, the two-frame link gave 240/240 at 99.33/s.
The corresponding one-frame link had three zero times and four unread
IDs. Sleep-based preparation delays overran, so use the fixed-work
comparison below for timing sensitivity.

Actual1797346209532 used next.mm. This repeated Target1797346037069,
whose phone video showed the desktop after testing. The initial run is
software-only. The repeat had all 2,160 IDs in order. With three buffers
and no additional work, explicitly requesting the previous confirmed
time plus 9 ms yielded 50.26 updates/s optically. With two buffers, requests
at +9 ms and +4 ms yielded 49.97 and 50.14/s. Only ordinary layer drawables
received timed requests. Display link drawables always used plain present().

| Preparation | Earlier draw outstanding | Pixel updates/s | Median start to display (ms) | Intervals over 15 ms |
| --- | --- | ---: | ---: | ---: |
| 5.5 ms | No | 50.03 | 19.34 | 179/179 |
| 5.5 ms | One | 92.97 | 19.34 | 27/359 |
| 3 ms | One | 93.07 | 19.22 | 27/359 |
| None added | One | 99.18 | 19.15 | 3/359 |

These four blocks used three buffers. The preparation interval is a
fixed busy wait before requesting the drawable, not an actual TE task.
With 5.5 ms preparation, the synchronous GPU work finished a median
6.65 ms after starting the draw. Presentation followed 12.69 ms later.
The results do not isolate a specific macOS component. The experiment
shows that a single refresh is possible but unreliable on this setup.

Across the 23 blocks with every ID and timestamp present, 5,180 IDs
yielded 5,134 comparable within-block intervals. The first ID has no
within-block transition and the second has no pair of such transitions.
No comparable interval differed by more than 5 ms between the centre
strip's interpolated parity crossing and Metal. See report.html, allRuns.csv
and each block's compare.csv in the local evidence directory.

Keep the synchronous return contract when callers need a confirmed
current onset. For continuous drawing, test one outstanding frame with
real TE workloads. Keep each confirmation attached to its own frame ID
and drain pending work at boundaries. Never substitute a prediction or
subtract a fixed refresh from a timestamp.

## Queued VSSR and buffered events

On 15 December 2026 we repeated the first Arbaclofen VSSR block on the
M1 Pro using native MATLAB R2026a, PTB drawing, the 3440 × 1440 external
display at 100 Hz, a laptop preview capped at 30 Hz and a 320-pixel patch.
Both runs used live Metal. The original packaged trial waited after every
refresh. The [queued trial](../teMetalFlicker.m) submitted the
complete five-second sequence. The change combines queueing with rounding
each reversal from the start of the trial. This comparison cannot separate
the effects of those two changes. The packaged study files were untouched.

| Target | Original icon Hz | Queued icon Hz | Queued patch Hz | Queued Metal Hz |
| --- | --- | --- | --- | --- |
| 6 Hz | 3.124, 3.118 | 6.003, 6.001 | 6.004, 6.003 | 6.003, 6.003 |
| 10 Hz | 4.927, 4.998 | 9.998, 9.995 | 9.999, 9.997 | 9.998, 9.998 |
| 15 Hz | 7.243, 8.333 | 15.013, 15.006 | 15.008, 15.007 | 15.007, 15.007 |

The Pixel 9 Pro recorded at 240 frames/s. Divide slow-motion video times
by eight. The rate is the number of rising-edge intervals divided by the
elapsed time from the first to last rise. The original loop produced 162
of 310 planned rises. In the queued run Metal and the patch showed 310.
The first icon analysis showed 309. The final dark interval of trial 1
did not cross the 32% rearm threshold. A distinct rise from 106 to 154
luminance units accompanied the last patch. Rearming at 35–46% gave the
same 310 rises. The table uses 40% rearm and 52% rising thresholds in
both runs. In trial 1 individual cycles ranged from 46.1 to 83.1 ms.
Phone versus Metal absolute onset residuals after subtracting the median
difference per trial were at most 3.7 ms at the 95th percentile. This
tests within-trial timing. It cannot measure constant display latency.

All six trial structs kept the same fields. Only onset, offset, actual
duration, `actual_fs_mu` and `acutal_fs_sd` differed. The last two legacy
fields summarise reciprocal half-cycle lengths. Do not read them as the
fundamental frequency. The queued log linked all 632 flicker and icon
events to confirmed frames. The original linked 12. Its reversal events
used the current time. Queued MATLAB log calls began a median 0.89 ms
after reported presentation for rising edges, with 3.88 ms at the 95th
percentile and 12.29 ms maximum.

### Marker bench

The [native serial test](../tests/metal/README.md#markers-on-the-next-refresh)
used Mac pseudoterminals. All eight codes per protocol arrived in order,
including an immediate marker and seven scheduled codes. Cancellation
produced no stray write. A deliberate 160 ms MATLAB stall did not block
the native writes. Across the small test the maximum scheduled write-start
delay from Metal's timestamp was 0.63 ms for Nijmegen, 0.80 ms for Ghent
and 3.00 ms for RobBinary57600. Same-frame codes share the timestamp but
are written sequentially. A pseudoterminal does not reproduce serial line
speed, USB buffering, amplifier response or a measured electrical edge.
Ordinary PTB buffered log delivery also matched its returned flip time.
PTB reported Vulkan timestamp timeouts during window setup. The results
do not validate PTB optical accuracy or a physical EEG system.

### RCT1 battery rehearsal

The first rehearsal attempted to treat nine FaceERP condition rows as 36
trials. The corrected harness samples the saved order for each block.
`SeqAll1797352760521` recorded all 23 entries in one TE session, including
216 FaceERP and 54 VSSR trials. Resting and auditory tasks used shortened
inputs, with replayed gaze, automated keys, skipped fixation prompts and
log events only. The source order was the saved Arbaclofen master list.
The study VSSR trial ran from a private staged copy. This is a compatibility
rehearsal. Only the separate first-block comparison was filmed.

[Reviewing the recorded transitions](../tests/metal/reviewRCTVSSR.m)
matched all 2,790 icon and patch rises, 2,790 falls and 108 icon boundary
events. The 5,688 markers each linked to the appropriate presentation in
their own trial. There were 401 intervals over 15 ms from first onset
through final blank. The longest was 20.004 ms.

| Target | Trials | Observed Metal Hz | Largest absolute phase error |
| --- | --- | --- | --- |
| 6 Hz | 18 | 6.003 | 34.20 ms |
| 10 Hz | 18 | 9.978–9.998 | 20.52 ms |
| 15 Hz | 18 | 15.007 | 23.72 ms |

In VSSR block 2, trial 4, three 20 ms gaps near rise 29 delayed that
onset by 34.2 ms. Rise 30 was 2.4 ms early. A good average rate can
coexist with uneven exposures. Gaze-contingent trials should still use
the ordinary path. The queue only suits stimuli known in advance.

Local evidence is under `CVPixel1797336634121` outside the checkout.
See `SequenceComparison.html`, `SeqBase1797351500237` (original),
`SeqOpt1797351967772` (queued) and `SeqAll1797352760521/vssr.csv`.

After this run we stopped the preview repainting on empty polls. The Mac
loopback test passed again, including ordered playback with no markers
or timing log. A final Pixel repeat (`SeqRep1797353591008`) showed 310
icon and patch onsets. Rates were 6.003–6.015, 9.996–10.000 and
15.011–15.016 Hz. Reset thresholds of 32–44% agreed on the repeat. The
46% check counted an extra rise in trial 2. In this trial the centred
absolute phone versus Metal residual reached 10.6 ms at the 95th
percentile. Use these results for frequency checks. Allow independent
optical and electrical tests before relying on individual marker latency.

## GEN2020 gaze responses on Metal

On 15 December 2026 the M1 Pro ran the [full GEN2020 ET replay](native-development.md#gen2020-et-on-the-external-display)
on the 3440 × 1440 external display at 100 Hz with the operator preview
on the laptop. This used PTB drawing and synchronous live Metal. The
reward decision depends on incoming gaze, so we kept the lab's own
refresh loop. The synthetic tracker followed active AOIs at 120 Hz,
with a programmed 220 ms response delay. GStreamer playback was muted.

The shared session completed all 90 trials, including the full videos
and speech pictures. No trial was skipped. We reopened 96,714 gaze rows,
three posthoc points and 613 events. Trial schema, order and event payloads
and ownership matched the internal recording. All 16 visual search first
looks agreed with the raw AOI files. The 16 inconsistent no-look flags
persist. All 35,889 reported presentations matched the native records.
The separate TE display link recorded 80,760 ticks with no detected gap
or overflow. That host build capped its debug clock file at 60,000 ticks.
There were no scheduled targets to use for a missed-deadline count.

### GAP from simulated eye movement to feedback

The lab defines SRT as the interval between the peripheral command and
the reward decision. Its median was 300.9 ms. The median first lateral
sample was 224.7 ms after that command, or 203.3 ms after the reported
target presentation. The intervals below start at the lateral sample
unless indicated. They include all 60 trials, including rejected ones.
They exclude tracker acquisition, display scanout and panel response.
No optical measurement was made in this run.

| Interval | Median ms | P95 ms |
| --- | ---: | ---: |
| First lateral sample to gaze update end | 9.8 | 22.1 |
| First lateral sample to first eligible sample | 25.0 | 25.0 |
| Eligible sample to gaze update end | 17.9 | 22.6 |
| That update end to refresh return | 12.5 | 12.9 |
| Refresh return to reward decision | 20.1 | 20.3 |
| First lateral sample to reward decision | 75.5 | 79.9 |
| Reward PlayStim call | 209.7 | 216.5 |
| Reward RefreshDisplay entry to presentation | 20.1 | 24.5 |
| First lateral sample to reward presentation | 306.4 | 318.9 |

Intervals overlap and each percentile is calculated independently.
The 24 ms dwell requires four consecutive samples spanning 25 ms.
TE polls after submitting its drawing. GAP reads the hit after its state
decision. On every trial the reward was presented two updates after the
poll that satisfied dwell. Among 6,480 contiguous GAP stimulus intervals
outside playback commands, 22 exceeded 25 ms. The median was 20.004 ms
and the longest 40.007 ms. The earlier internal PTB run had 222.6 ms
median shift to reward and 268.9 ms median SRT. Changes included the
monitor, preview, GStreamer and backend. This comparison cannot isolate
the cost of any one change.

### A validity check uses the wrong region

All 60 shifts were in the requested direction but only 24 trials passed.
The lab and master GAP functions both compute the opposite-side metric
using `ps.aoi.GetMetrics(psOnLoc, rewOnLoc)`, which queries the target.
Over 25% of samples on target causes rejection. A longer decision delay
can therefore turn correct looks into exclusions. Reconstructing the
target proportion reproduced all 60 saved flags. The mirrored opposite
region had no samples during these windows. Using it would pass all 60
synthetic trials. The prior internal run passed all 60 under the original
rule. This does not determine how many participant trials were affected.

### Two diagnostic GAP replays

We reran popout and the first 12 GAP conditions, checking the side and
condition order against the full session. Changes stayed in private copies.
The comparison includes all responses irrespective of the saved flag.

| First 12 trials | Shift to decision | Decision to reward display | Shift to reward display | Dwell satisfied to display |
| --- | ---: | ---: | ---: | ---: |
| Original lab trial | 74.4 ms | 229.1 ms | 304.8 ms | 279.8 ms |
| Omit reward playback | 74.1 ms | 19.0 ms | 93.2 ms | 68.2 ms |
| Also check peripheral gaze before choosing state | 55.3 ms | 19.0 ms | 74.3 ms | 49.3 ms |

All 12 trials improved in each comparison. Checking the hit earlier
reduced the updates after the eligible poll from two to one. The
central and peripheral sounds still ran. These separate runs do not
establish what a real nonblocking audio implementation would achieve.

Both diagnostic copies also held the initial size for the first 66 ms of
the pulsing animation. The first size keyframe is at 1/15 s and the
interpolator fills the preceding entries with zeros. Three earlier
diagnostic attempts without this guard raised GL_INVALID_OPERATION
on trial 7 after the first reward frame. The original long sound call
normally bypasses those entries. The guard affects later frames only.
Validate nonzero rectangles before changing the reward audio path.

See `CVPixel1797336634121/GenMetal1797353904705/GEN2020.html` for the
trial traces. That directory includes the original and guarded diagnostic
scripts, the timing and validity reviews and the earlier internal records.
The two successful diagnostic runs are `GenHold1797354893512` and
`GenFast1797354959940`. No production task or archived study data changed.

### GAP after the stimulus lookup fix

On 15 December 2026 the MATLAB profiler attributed 846 of 864 ms across
four PlayStim calls to LookupIndex **after** PlayMovie returned. The
collection compared the sound with all 120 loaded stimuli using isequal.
In a separate instrumented block, median reward rewind and play together
took 0.50 ms and lookup took 205.59 ms. The stimulus lookup now checks
handle identity. These timings measure the command path. The speaker was
muted and we did not measure acoustic onset.

We repeated the first popout and 12 GAP trials twice on the same external
setup using the regular presenter and all sounds. Both private task copies
held the initial width during the pulsing animation's zero-size prefix.
The second copy moved the peripheral hit check from after the state switch
to immediately before it. Each run issued 38 playback calls and 101 events.
The event order matched. Both runs included all 12 correct shifts.

| Median interval, ms | Usual GAP order | Earlier hit check |
| --- | ---: | ---: |
| First lateral sample to eligible sample | 25.0 | 25.0 |
| Eligible sample to end of gaze update | 10.0 | 10.9 |
| End of update to refresh return | 8.6 | 8.0 |
| Refresh return to reward decision | 20.5 | 0.7 |
| Reward PlayStim | 1.83 | 1.77 |
| Other work before reward refresh | 1.0 | 1.4 |
| Reward refresh entry to reported presentation | 25.5 | 24.8 |
| Eligible sample to reported presentation | 67.5 | 47.9 |
| First lateral sample to reported presentation | 92.5 | 72.9 |

The last two rows are totals. Medians are independent. The usual reward
refresh spent 2.8 ms before submission, 1.8 ms submitting and 20.9 ms
from submission return to reported presentation. The last interval overlaps
TE work on gaze and preview. The eligible sample can arrive between polls,
so the interval to update end includes the sampling schedule. Neither
interval measures CPU cost alone. No camera or physical tracker was used.

The earlier check saved one update on all 12 trials. Median task SRT
changed from 287.3 to 267.7 ms. Valid counts were 10 and 12 respectively
under the existing opposite-side rule. The shifted marker changes the
measurement window. Keep this diagnostic change separate from the engine
fix when comparing studies. The staged files and per-trial summaries are
under `CVPixel1797336634121/GapCentral1797355797472` outside Git.

### Polling after the wait in GAP

On 15 December 2026 we tested the earlier GAP hit check with the same
animation guard, muted sounds, 120 Hz simulated gaze and 100 Hz external
Metal setup. A private presenter moved the single tracker update, including
AOI processing, to the end of RefreshDisplay after the presentation wait.
Preview drawing stayed before the wait and used the previous poll. Each
run began with popout and then 12 GAP trials. All 48 shifts were correct
and valid. The two orders matched on events within each pair. All reported
presentations matched the native log. No camera or real tracker was used.

The simulated response delay controls when the shift falls relative to
the approximately 20 ms update cycle. It precedes the measured interval.
Values below are medians from the first lateral sample to reported reward,
including the 25 ms dwell.

| Simulated response delay | Usual poll | Late poll | Saving |
| --- | ---: | ---: | ---: |
| 220 ms | 72.1 ms | 69.1 ms | 3.0 ms |
| 230 ms | 81.4 ms | 62.4 ms | 19.0 ms |

Across the two delays the mean fell from 77.6 to 66.0 ms. The run order
was late, usual, usual, late. Two fixed delays cannot predict the saving
for real gaze. The interval from the last peripheral frame to the first
reward frame remained about 30 ms in both orders.

Across consecutive buffered frames within GAP animations, median age of
the latest sample available for drawing at reported presentation fell
from 36.8 to 24.3 ms. Median work after the main wait rose from 0.63 to
1.62 ms. Intervals over 25 ms rose from 125/2833 to 611/2580, mostly
in the first six trials of each run. Mean update rate fell from 48.9 to
44.7 per second. Keep the usual order pending a test of cheaper late
updates. The private patch, trial data and comparison are in
`CVPixel1797336634121/GapLate1797356173980` outside Git.

### GAP sample-based SRT

GAP version `gap.0004_20261215` keeps the original task order and time
units. The external master and staged GEN2020 copies use the same
`gap_sample_srt.m` helper. Include it with `gap_trial.m` and `gap_ver.m`
when packaging the task. Recorded field names are lowercase.

| Trial field | Meaning in seconds |
| --- | --- |
| `srt` | Original GAP_PS_GAZE command time minus GAP_PS_ONSET command time |
| `psfliptime` | TE time returned by the first RefreshDisplay drawing the peripheral stimulus |
| `psentrytime` | First sample in the first qualifying target look |
| `srtsample` | psentrytime minus psfliptime |

After a gaze response the task scans the peripheral AOI history through
the reward decision. Each sample needs at least one valid eye inside the
region. An invalid or outside sample breaks the run. The qualifying run
must span 24 ms. Its first sample determines entry, so the dwell does
not add to the measured SRT. A look that starts after activation but
before the reported frame retains a negative interval. A skip, timeout
or absent dwell leaves entry and sample SRT NaN. No usable frame time
also leaves sample SRT NaN. Apply trial validity separately.

On 15 December the external 100 Hz Metal bench ran the first popout and
12 GAP trials per version with simulated 120 Hz gaze. [The review](../tests/review_gap_timing.m)
matched all 24 sample intervals to the raw simulated lateral shifts and
first target frames, and all historical intervals to the command markers.
Median command and sample SRTs were 290.8 and 198.8 ms in the master run,
287.4 and 199.0 ms in the staged GEN2020 run. The existing opposite-side
rule rejected six and five trials respectively. All 101 events per run
matched the previous order. The comparison includes rejected trials.
No physical eye tracker or optical reference was used.

Put the updated external GAP folder on the MATLAB path for
[the focused tests](../tests/test_gap_sample_srt.m). The optional second
review output includes SampleSRTMs and leaves it NaN for earlier sessions.
The source variants, backup and comparisons are under
`CVPixel1797336634121/GapSRT1797356612060` outside Git.

### GAP online validity

GAP version `gap.0005_20261215` uses the same side decision for drawing
and scoring. Previous versions tested the target AOI for opposite looks
and compared the text side code with numeric 1 when assigning regions.
Both `gap_trial.m` and `gap_trial_eeg.m` now call `gap_opposite_validity.m`.
Include that file when packaging the external task. The existing
SACCADE_TO_OPPOSITE region covers the outer 35% on the opposite side
and the middle half vertically. The task uses the existing command
window and GetMetrics denominator. Exactly 25% passes. Higher proportions
or no valid samples fail. Other online checks, event timing, SRT calculations
and independent offline processing are unchanged.

On 15 December the corrected check passed all 60 saved synthetic shifts
from the original external run, 30 per side. Applying the other saved
criteria gave 60 valid trials compared with 24 originally. This comparison
concerns online counts only. Fresh runs passed all 12 master and 12 staged
GEN2020 trials, plus one EEG trial per side using the log relay without
EEG hardware. Both SRT measures matched raw samples and events in the
standard trials. [Focused tests](../tests/test_gap_opposite_validity.m)
cover wrong-side looks, the event window, the threshold and missing gaze.
The comparison and staged tasks are under
`CVPixel1797336634121/GapValidity1797357193688` outside Git.
