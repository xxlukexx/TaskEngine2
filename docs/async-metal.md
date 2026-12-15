# One frame ahead on the external Metal display

15 December 2026 Â· dev-v1 Â· M1 Pro Â· native MATLAB R2026a Â· PTB drawing Â·
3440 Ã— 1440 at 100 Hz Â· 30 Hz laptop preview

[How to choose the mode and read the timestamps](v1-alpha.md#one-frame-ahead-on-metal)

## How we compared the runs

The reference runs used synchronous Metal for ordinary updates. Both
versions used queued playback for VSSR. The new presenter submits the next
draw before waiting for the previous one. The supplied time can therefore
be in the future. Only the timing recorder and native log can establish
whether a prediction matched Metal. No camera, live EEG or physical eye
tracker was used in this comparison.

We reopened the synthetic tracker files and checked trial fields, MATLAB
classes, markers and trial ownership. The tasks ran serially because they
share the display. The master harness uses short fixtures and simulated
operator actions. The four archived folders were excluded, oddball was a
chooser and restingstate had no presentation code.

[reviewMetalPredictions](../tests/metal/reviewMetalPredictions.m) matches
each timing block to an ordered range in the native log and verifies
the confirmed timestamps and any recorded frame IDs. Effective Hz counts
consecutive ordinary calls inside the same animation and trial, divided
by their total elapsed time. It includes deliberate holds and repeated
images. A long interval exceeds 15 ms. Neither this count nor the update
rate establishes the speed of movie content. Single displays and queued
playback have no ordinary animation rate.

A prediction is early if the drawable is more than 5 ms later, and late
for the converse. The denominator excludes calls already confirmed.
Linked events have an exact, unique match to a predicted task return in
the same trial. Other commands and unlinked timestamps are outside this
test. Log dispatch can occur before presentation. It says nothing about
the timing of a hardware pulse.

## Master tasks

[Per-task timings and output checks](evidence/async-master.csv)

- All 42 entries produced 50 trial rows with matching field names and
  classes. The tracker tied all 50 to the correct task registration.
  Only FastERP changed its entry point source and version.
- Of 40 entries with ordinary animation pairs, 38 had median intervals
  near 10 ms. The median of the 40 effective rates increased from 48.1 to
  92.7 Hz. Pooling all intervals, including long holds, gave 38.5 and
  75.0 Hz. Rocket reached 65.1 Hz and FOMO remained near 6 Hz. Singing
  had a single static update and vis_ss used queued playback.
- 10,874 of 11,445 predicted times selected the correct refresh. Of the
  571 errors, 564 were early and seven late. Six of 53 events linked to
  predictions were early. Breakimg, image, ns_pip_peppa and plr missed
  the first onset by 10 ms, dancingladies by 20 ms and ns_pip_local_lang
  missed the offset by 10 ms. The affected tasks varied between runs.
- FastERP initially failed because its first keyframe used current time
  minus a future onset. Version 3 uses the display clock for both times.
  The rerun reproduced all nine markers and the three recorded phase
  durations to 0.1 ms.
- 39 of 42 entries matched event payloads and ownership exactly.
  Breakimg and foodpref included distinct stimulus objects with the
  same filenames and event order. Foodpref also recorded the measured
  response time (225.5 versus 217.6 ms).
- The ms trial kept the same initial trajectory. Its workbook had 137
  nonzero position rows before and 258 after, plus one trailing zero
  row in each. All coordinates of the first 137 positions agreed. The
  task advances per call and recorded five versus eight bounce markers.
  Using the 2.5 cm ball width to scale the logged left rectangle, mean
  horizontal speed rose from 7.6 to 14.3 cm/s. Do not pool these runs as
  equivalent motion. A time-based trajectory needs a separate task change.

## GEN2020 ET

[Seven tasks](evidence/async-gen.csv) Â· [Paired GAP trials](evidence/async-gap.csv)

The two full runs used the same seven task entry files, the same list
and 120 Hz simulated gaze. All 90 rows retained their fields and classes.
All 613 marker payloads, their order and trial membership matched.
All 16 search first looks agreed with the raw gaze data. No no-look flags
contradicted the gaze data. The new run included 90,280 samples and three
posthoc points. No speech or movie trials were skipped.

| Measure | Synchronous | One frame ahead |
|---|---:|---:|
| Overall ordinary updates/s | 49.68 | 97.39 |
| GAP updates/s | 49.03 | 97.92 |
| Correct and valid GAP trials | 60/60 | 60/60 |
| Median command SRT | 288.2 ms | 268.5 ms |
| Median sample SRT saved by GAP | 198.7 ms | 204.9 ms |
| Median confirmed target onset to first lateral sample | 198.7 ms | 203.8 ms |
| Median first lateral sample to confirmed reward | 91.0 ms | 64.0 ms |
| 95th percentile first lateral sample to confirmed reward | 106.9 ms | 74.7 ms |
| Median end of dwell to confirmed reward | 66.0 ms | 39.0 ms |

Reward latency fell in 59 of 60 comparisons by trial position, with a
median paired reduction of 25.8 ms. The replay clock starts from the
task's AOI activity. A changed target-to-sample time is not a change in
human reaction speed.

Metal confirmed the predicted refresh on 69,072 of 70,646 calls (97.77%).
Two of 89 linked predicted events were off by 10 ms, both in emotion.
GAP's sample-based SRT uses a saved target onset and cannot be checked
from event payloads alone. In GAP trials 9, 31, 50 and 52 it was 10 ms
too long. In trial 32 it was 10 ms too short. The independent check uses
the actual recorded gaze sample and confirmed first peripheral drawable.
Keep the command SRT for compatibility and use confirmed onsets for
scientific analyses. A task update could use a single confirmed first
target call and keep the remainder of the animation asynchronous.

## RCT1 rehearsal

[Per-task timing](evidence/async-rct.csv) Â· [FaceERP](evidence/async-faceerp.csv) Â· [VSSR](evidence/async-vssr.csv)

All 23 blocks completed. The 281 trial rows matched on fields and MATLAB
classes. All 6,411 event payloads matched on order and ownership. This
rehearsal used the RCT1 trial orders for FaceERP and visual steady state,
short resting and auditory fixtures and skipped fixations.

Ordinary updates rose from 49.50 to 94.83 Hz. Of 39,033 predictions,
1,942 were early and two were late by one refresh. There were 83
wrong-refresh stamps among 659 linked predicted events. One was in
restingvideos2. The remaining 82 were FaceERP phase boundaries.

| FaceERP phase | Predicted events | Wrong refresh |
|---|---:|---:|
| Fixation icon | 215 | 52 |
| Face or house | 216 | 17 |
| Blank | 216 | 13 |

These results used FaceERP 4. See the [FaceERP 5 follow-up](faceerp.md)
for the comparison with a queued trial on the same display.

One further fixation icon returned a confirmation. All 17 wrong stimulus
onsets were 10 ms early. The log-only relay was called a median 8.73 ms
before stimulus presentation. That is a dispatch measurement and is
distinct from the event stamp. This rehearsal did not send EEG pulses.

For all 216 stimuli we checked the tracker against the actual returns.
FaceERP subtracts first from last stimulus draw. This yielded medians
of 500.1 and 510.1 ms. Using confirmed first stimulus to confirmed first
blank instead gave 520.1 ms in both runs. The latter measures the time
until the image was replaced. Keep the distinction in offline analysis.

| Target | Trials | Confirmed cycles | Synchronous session | Async session |
|---|---:|---:|---:|---:|
| 6 Hz | 18 | 540 | 6.003 Hz | 6.003 Hz |
| 10 Hz | 18 | 900 | 9.997 Hz | 9.995 Hz |
| 15 Hz | 18 | 1,350 | 15.007 Hz | 15.004 Hz |

Both runs used PlaySequence. All 2,790 onsets matched patch rises and
registered transitions in the new run. Intervals over 15 ms increased
from 195 to 327, with no interval above 20.01 ms in the scored sections.
Largest absolute phase error rose from 23.46 to 23.87 ms. One run per
configuration cannot attribute that variation to the new presenter.

## Additional checks

The [boundary test](../tests/metal/metalAsyncTest.m) confirmed all 108
draws, including the final pending draw, transitions between synchronous
and asynchronous calls, buffered events and a non-log relay. The animation
table matched the timing sidecar. The three [serial loopbacks](../tests/metal/markerLoopback.py)
matched the expected Nijmegen, Ghent and RobBinary57600 bytes. Scheduled
writes started 0.44 to 2.92 ms after reported presentation on simulated
ports. These checks do not establish USB, amplifier or optical delays.

The 17 MATLAB clock, sequence, software and master tests passed, along
with the task version test. The Windows analysis used saved recordings.
Display and media trials ran on the Mac.

## Reproducing the comparison

Use the [rehearsal commands](v1-alpha.md#rehearsals) with a fresh output
directory each time. Reopen the two master sessions with
`compare_master_sessions` and the two pairs of fixed study lists with
`compare_timing_sessions`. Run `reviewMetalPredictions` on each closed
battery. For GAP compare the task's SampleSRTMs with TargetDisplayToShiftMs
from `review_gap_timing`. Use `reviewRCTVSSR` for confirmed flicker cycles.

Reference folders were AlphaMaster1797359103374, AlphaGen1797359414899
and AlphaRCT1797358261426. New folders under Ahead1797362331959 were
MasterRepeat1797362834450, Gen1797363114386 and RCT1797363903048.
The incomplete FastERP run Master1797362489223 is excluded from the
reported comparison. The deployed study scripts and shared master
materials were left unchanged.
