# Native Metal timing experiment

This is an opt-in bench test for the M1 Pro, macOS 26.7.3 and native
MATLAB R2026a. Run a standalone sequence or use the
[TE integration](#te-integration) below. The
[PTB wait experiment](../../docs/presentation-clock.md#where-the-second-refresh-goes)
explains why this test queues work and collects display timestamps later.

## Run on the development Mac

Use the built-in panel as the primary display. The code checks for an
external Core Graphics display 2 at 3440 × 1440 and 100 Hz. Check physical
identity on any other machine. Keep OBS off. Close PTB windows first.
In standalone mode an opaque black window covers the laptop by default.
The desktop returns at the end. Keep a second control channel available.
This prototype targets prerecorded stimuli and displays a guard pattern
before and after each sequence.

Copy the [native sources and build script](../../native/metal/) to a private build folder outside the checkout.
Run `sh buildMetal.sh` there with Xcode command line tools. Set MATLAB_ROOT
if MATLAB is installed elsewhere. Add the build folder to MATLAB's path.
Rebuild both binaries together, with the MEX unloaded.
Add this checkout's tests/metal folder to the MATLAB path for the M files.
Check `which teMetal -all` and `which metalRCT -all` before running.

```matlab
assert(isempty(Screen('Windows')))
folder = tempname;
frames = metalSequence(folder, 1:960);
disp(frames(~frames.Valid | frames.IntervalMs > 15, :))
```

For a 10 Hz icon, copy an opaque 8-bit RGB PNG into a fresh directory as
`img01.png`. The shader displays the texture centred at native pixel size
against RGB 20. Flatten alpha onto this background beforehand. The test
does not reproduce TE sizing, colour calibration, trigger or gaze behaviour.

```matlab
folder = tempname;
mkdir(folder)
copyfile(iconFile, fullfile(folder, 'img01.png'))
cycle = [-ones(1,5), 8192*ones(1,5)];
frames = metalSequence(folder, repmat(cycle, 1, 100), 1);
```

## TE integration

For the maintained v1 implementation follow the [build and preflight guide](../../docs/v1-alpha.md).
To record the first RCT block from companion source, create a new output
folder and call `metalRCT(folder,true,true,6,visTaskDirectory)`. Supply
the folder containing the updated vis_ss_trial.m. Omit the fifth argument
only to reproduce the earlier packaged-source comparison below.

This experiment requires PTB screen 1 on the same external monitor.
The test scripts open PTB first, then call `pres.StartMetal(newDirectory)`.
PTB still draws the main layers and runs the ordinary laptop preview.
The MEX reads the finished OpenGL back buffer into shared memory.
The host presents that composite in an opaque external Metal window.
PTB startup and its initial splash remain outside the Metal measurement.
Closing the TE windows shuts down the host. Use fresh output folders.

```matlab
folder = tempname;
mkdir(folder)
metalGazeCounter(folder,false,240)

baseline = tempname;
mkdir(baseline)
metalRCT(baseline,false,false)
queued = tempname;
mkdir(queued)
metalRCT(queued,true,false)

report = manual_master_timing(root,tempname,100,[],1,2,true,'metal');
gapFolder = tempname;
manual_master_timing(root,gapFolder,100,repmat("gap",5,1),1,2,true,'metal');
reviewMetalGap(gapFolder)
```

The camera argument is second for [metalGazeCounter](metalGazeCounter.m)
and third for [metalRCT](metalRCT.m). When true, start recording after
`ready`, create `go`, and stop after `finished`. Check the MATLAB result
as well. A marker alone does not establish that all checks passed.
Run in a disposable test session. The RCT1 harness expects the Arbaclofen
package on this Mac, redirects stimuli into the output folder and skips
fixation. Queued mode checks the study source hash and runs a private
copy with [a replacement animation loop](../../teMetalFlicker.m).

Ordinary RefreshDisplay now allows [one pending presentation](../../docs/v1-alpha.md#one-frame-ahead-on-metal).
VBLSecs and StimSecs both hold Metal presentedTime after confirmation.
FlipEndSecs records the end of the MATLAB prediction or wait. There is no PTB beam position or missed
flag. Scheduled PTB flips are incompatible with this mode. Use the
unscheduled recording and inspect intervals. A repeated image during
idle is unscored. Inspect native/host.log and native/frames.csv.

For the opt-in flicker loop, a single play command contains 501 slots.
Image 1 is dark, 2 is the icon and 3 adds the white patch. Slot is
one-based within the command. After a hold the host advances the next
available slot, padding the tail with the final blank. Compare Slot,
Code and Presented. LogMetalFrame records the native draw start, commit,
presentation and callback arrival in the presentation clock, leaving
unavailable PTB fields missing. The legacy TimingData table covers
ordinary RefreshDisplay calls only. Never use the queued loop for
arbitrary task frames, gaze responses, hardware EEG or participant sessions.
An interruption aborts the validation run.

## Long Metal sessions

The live backend starts with 2,000,000 frame records, about 5 h 33 min
at 100 submissions/s. Preflight and all tasks share this storage. Idle
redraws do not consume frame records. Rebuild the host, teMetal and
teMacRefresh together with `buildTaskEngine` after changing the layout.

Before submitting a frame or sequence that would exceed capacity, the
MEX extends the shared file in blocks of 2,000,000 records and waits for
the renderer to map them. Old records and outstanding callbacks keep
their addresses. The host logs the new capacity and the first submission
after growth in `host.log`. Check adjacent presentation intervals for a
pause. No frame IDs or marker receipts are recycled. Sufficient local
storage and memory are required. The two Core Video recorders each
grow independently in blocks of 2,000,000 ticks.

To check the actual boundary without a display, run the following from a
writable scratch directory with the checkout root in `TE`.

```sh
xcrun clang++ -std=c++17 -O2 "$TE/tests/metal/metalGrowth.cpp" -o checkGrowth
./checkGrowth
```

For a live stress test, copy the native source files to a fresh scratch
directory and run `sh buildMetal.sh test-growth` there. This test build
uses eight frames per block. Compile teMacRefresh with the same
`-DTE_METAL_GROWTH_TEST` flag. Select the scratch binaries in a test
MATLAB session and verify the paths. Run [metalAsyncTest](metalAsyncTest.m)
and [metalMarkerTest](metalMarkerTest.m) with the pseudoterminal.
Check the capacity changes in the two host logs and verify the marker
bytes. Never install this test build on the study path.

## Playing a sequence in a task

Use `PlaySequence` for a known series of static images, such as a flicker,
a fixed exposure or a mask. PTB and TE draw each distinct composite once.
The Metal host then presents the sequence while MATLAB processes confirmations,
checks keys, updates gaze and shows a best-effort preview. MATLAB returns to
the task after the whole sequence. Keep using `RefreshDisplay` when a new
gaze sample, video frame, sound or task decision determines the next image.

```matlab
pres.DrawBackColour()
blank = pres.CaptureFrame();
pres.DrawStim(stim,rect)
image = pres.CaptureFrame();

% Show the stimulus for five refreshes, then return to blank.
sequence = teSequence([repmat(image,1,5) blank]);
pres.SendEvent(10,'on_next_refresh');
sequence.SendEvent(6,11)
[onset,offset,times,slots] = pres.PlaySequence(sequence);
```

* Open the [live Metal window](#te-integration) first. The prototype requires
  this Mac's 100 Hz screen. Leave the PTB scheduler and EEG heartbeat off.
  Use a new set of captures for each call. A regular refresh discards them.
  Up to eight different images may be reused, in any order. Each capture
  consumes the drawing buffer and resets the background. `CaptureFrame(true)`
  includes the enabled white sensor patch for every use of that image.
* A numeric vector passed directly to `PlaySequence` uses ordered playback,
  as does `teSequence(frames)`. Every slot is shown in order, so holds
  lengthen the sequence. The first two outputs are TE times for the first
  presentation and the first presentation of the final slot. Include an
  explicit final blank to measure stimulus offset. The remaining outputs
  pair each confirmed time with its one-based schedule position.
* `teSequence(frames,'phase',starts)` allows phase recovery. Each entry in
  `starts` begins a new epoch, starting at 1. After a confirmed delay the
  host can skip slots, then repeat the final image to drain the queue.
  Positions past the end refer to this last image. An event at the start
  of an epoch follows its first actual frame if the exact starting slot is
  skipped. Without `starts`, each slot is its own epoch. A completely
  skipped marked epoch raises an error. Keep each epoch visually meaningful.
  See [the VSSR schedule](../../teFlickerSequence.m) and
  [the RCT1 adapter](../../teMetalFlicker.m).
* Use `sequence.SendEvent(slot,code,'eeg')` to target a relay, or
  `sequence.SendRegisteredEvent(slot,key)` for an event defined by the task.
  Pending presenter events come before first-slot events. A missing
  confirmation, abort or missing marker invalidates the run. Already sent
  hardware events cannot be withdrawn. Close the session after an abort.

## Markers on the next refresh

```matlab
pres.SendEvent(10,'on_next_refresh');
pres.RefreshDisplay();

pres.SendRegisteredEvent('PICTURE_ONSET','on_next_refresh');
pres.RefreshDisplay();
```

Buffering returns NaN. Only the next participant refresh or sequence consumes
the pending list. `pres.CancelFrameEvents()` explicitly abandons it. Trial and
session boundaries also clear it. Passing the outstanding return value to a non-log relay waits
for that drawable. Other numeric times retain immediate dispatch. With PTB the marker uses the returned VBL. With Metal it uses
the drawable's presented time. Use `teReviewTiming` to compare the event,
presentation and relay times. An exact timestamp match does not imply a
simultaneous write.

Ordinary relays still run in MATLAB when it receives confirmation. A relay
such as Enobio can use the supplied timestamp. A device that simply reacts
to a byte will see any MATLAB delay. For the latter case the experimental
[serial relay](../../event_relays/teEventRelay_MetalSerial.m) runs a native
writer independently of MATLAB and the preview. Register one port under
`eeg` after `StartMetal`. The session owns the port until shutdown.

```matlab
pres.EventRelays('eeg') = teEventRelay_MetalSerial(port,'Nijmegen');
```

The available protocols are Nijmegen (one byte at 115200), Ghent (A plus
three digits at 9600) and RobBinary57600 (byte, pulse, zero and a low
interval). Use integer codes 1–255. Text labels have no serial encoding.
Writes for a frame are serialised. Use one code when simultaneity matters.
The receipt gives the host write start and drain time. USB, trigger-box
and amplifier latency need independent measurement. The existing serial
relays have not changed.

To check the software path without EEG equipment, run
`python3 markerLoopback.py Nijmegen /absolute/path/to/new/results`
from this test directory on the Mac. Run the printed MATLAB command
in the prepared session within 90 seconds. Verify **both** the byte
comparison in the terminal and the assertions in
[metalMarkerTest](metalMarkerTest.m). Repeat in fresh directories with
Ghent and RobBinary57600. The probe deliberately blocks MATLAB for
160 ms and checks that writes still complete during that pause.

## Repeating the RCT1 check

Use `metalRCT` above for the matched first block. For the shared presenter
test, supply the absolute path to the development copy of `_master/tasks`.

```matlab
folder = tempname;
report = manual_master_timing(root,folder,100,[],1,2,true,'rct1');
disp(report(strlength(report.Folder)>0,{'Task','Status','Rows','Note'}))
trials = reviewRCTVSSR(folder);
```

The fourth argument can select battery positions. The full run uses the
23 saved Arbaclofen entries, including nine packaged VSSR blocks and six
FaceERP orders. Only private copies of the packaged VSSR loop are changed.
Other tasks use master code with abbreviated audio and resting inputs,
automatic keys, skipped fixation prompts, simulated gaze and a log relay.
Inspect the report for failures before interpreting the VSSR review.
[The review](reviewRCTVSSR.m) checks actual recorded stimulus transitions,
patch states and event links by trial. It cannot establish monitor output.
Compare with the [camera measurements](../../docs/presentation-clock.md#queued-vssr-and-buffered-events).

## Standalone interface

[metalSequence](metalSequence.m) opens one session and queues the trial.
The optional fourth input selects the laptop cover. A true fifth input
waits for a file named `go` in the new folder, for the remote camera rig.
For incremental input use the following calls from a MATLAB function.

```matlab
teMetal('open', folder, count, imageCount, double(coverLaptop))
cleanup = onCleanup(@() teMetal('close'));
teMetal('submit', codes)
[rows, state] = teMetal('poll');
```

* Use an absolute, new directory and 1–8191 total frames. Supply zero to
  32 numbered images in advance. Pass real double vectors of integers.
  Codes 0–8191 generate optical counters, 8192 draws a blank, and negative
  codes select images in order from -1 to -32. Sequence number, independent
  of code, identifies each request. No PTB window or texture IDs are used.
* The first submission starts a 30-frame guard. Subsequent chunks must be
  queued before the display needs them. The host aborts on underrun.
  It times out after 100 seconds without initial input. Close the session
  on any error. Do not count unsubmitted CSV rows after an aborted run.
* Poll repeatedly. State 1 is armed, 2 running, 3 complete. Each poll
  delivers only new consecutive rows. The final poll also reports missing
  callbacks. Columns are sequence, code, render start, drawable acquisition,
  commit, presented time, callback arrival and callback flag. Host times
  are seconds. Use Presented for intervals with two valid endpoints.
  A zero timestamp is invalid. Never substitute callback time for onset.
* [teMetal.cpp](../../native/metal/teMetal.cpp) launches [teMetalHost.mm](../../native/metal/teMetalHost.mm)
  beside the MEX. [MetalSession.h](../../native/metal/MetalSession.h) defines the shared
  memory. MATLAB publishes codes, a native worker renders them, and each
  Metal drawable callback publishes its own result. No MATLAB calls occur
  on the rendering or callback threads. The host requests a short real-time
  thread budget, uses three synchronised drawables, and keeps a parallel
  Core Video log. The older CVDisplayLink API is deprecated on this SDK.
* The helper writes `frames.csv`, `clock.csv`, `host.log`, `session.bin`
  and camera markers. The MATLAB wrapper saves `metal.mat`. Keep these
  outside the repository. The MATLAB result is the primary analysis table.
  CSV row order identifies the sequence. Use a new session after rebuilding.

Apple documents [presentedTime](https://developer.apple.com/documentation/metal/mtldrawable/presentedtime)
as the drawable's display time. Optical checks are still needed. This clock
does not measure photon onset, EEG latency or the delay after a gaze change.
The first tests showed roughly three refreshes of queue latency. The current
API cannot retract queued stimuli or replace interactive RefreshDisplay.
Keep it out of participant sessions.

## Optional GPU diagnostics

[gpuTrace.mm](gpuTrace.mm) samples GPU activity on the tested M1 Pro.
Build it separately in the private build folder. The following example
samples every 10 ms for up to 45 seconds. Supply the new session folder.

```sh
clang++ -std=c++17 -O2 -fobjc-arc -framework Cocoa -framework QuartzCore -framework IOKit gpuTrace.mm -o gpuTrace
./gpuTrace "$folder" 10 45
```

Start it after the Metal host has opened and before submitting frames.
It stops early on the host's finished marker. The first sample per slot is
a baseline. The logger records changed values only. It enumerates clients
at launch and will miss later arrivals. Inspect sampling.csv to verify
coverage. GPU clients are grouped by process ID, registry entry and slot.
LastSubmit in gpu.csv is the driver's lastSubmittedTime scaled by 1e-9
to match host seconds on this machine. It can repeat when a time counter
changes. Deduplicate when estimating submission cadence. Keep the raw
accumulatedGPUTime and its difference separate from the submission time.
These AGX fields are undocumented and need rechecking on other machines.

The one-time windows.csv contains process names, window geometry and
levels. The logger does not read window titles or content. Keep diagnostics
local. Apple describes the [window information API](https://developer.apple.com/documentation/coregraphics/cgwindowlistcopywindowinfo(_:_:)).
Window presence and GPU submissions are clues. They do not attribute an
individual missed refresh to a process or expose every composition decision.
Run the same test with logging off to check for measurement effects.

## Gaze profiling

Use the display arrangement above. Copy the native sources into a separate
private folder and run `sh buildMetal.sh profile` there. This builds both
binaries with TE_GAZE_PROFILE and writes native/stages.csv alongside the
ordinary native log. With the host stopped, run `clear teMetal`, add that
folder first on the MATLAB path and check `which teMetal -all`. Remove it
afterwards with the MEX unloaded. The standard build omits native stage
logging. Keep the MATLAB traces for a control by supplying the same fourth
argument to metalGazeCounter in that build. reviewMetalGaze requires stages.csv.

```matlab
folder = tempname;
mkdir(folder)
metalGazeCounter(folder,false,240,[1 2 4 3 2 3 1 4 3 4 2 1 4 1 3 2])
[profile,changes,summary] = reviewMetalGaze(folder);
disp(summary)

other = tempname;
mkdir(other)
metalGazeSweep(other)
```

In the counter, modes 1 and 2 update preview and modes 3 and 4 suppress
updates. Even modes poll again before deciding. The review matches the
saved MATLAB times to Metal and checks every side change. Use changes for
response latency and profile for frame costs. Preview, wait and callback
durations overlap other stages or follow display.

The sweep first selects between cached images (cached.csv), then varies
submission time (sweep.csv). For selections.csv, even modes allow one
earlier selection to remain pending and modes 3 and 4 target a later poll.
Match on Presented and verify the side against native Code. For each
within-block step in `floor(round(SampleSeconds*120)/17)`, subtract
`Start + step*17/120` from Presented to measure response in seconds.
Readback timestamps refer to the original captures in this test.
See the [measured results](../../docs/presentation-clock.md#gaze-latency-profile).
