# FaceERP phase timing on the 100 Hz Metal display

15 December 2026 · M1 Pro · MATLAB R2026a · 3440 × 1440 at 100 Hz · PTB drawing · immediate laptop preview capped at 30 Hz

## Where the errors came from

FaceERP 4 repeatedly drew each static image. It used the first return
from RefreshDisplay for both the event and the start of its elapsed-time
loop. The presenter estimated which display refresh would contain that
image using Core Video, Metal submission time and the preceding confirmed
onset. The estimate could precede presentation. Metal supplied the actual
drawable time later, by which point the trial had copied the estimate.

In the [original RCT1 rehearsal](async-metal.md) the relative risk varied
by phase. Here a miss is a task timestamp more than 5 ms from its own
drawable. Between-call time runs from the preceding FinishedSecs to the
next EntrySecs. It includes TE bookkeeping and task work before the next
RefreshDisplay. The first call of each trial is excluded.

| First image | Predicted | Wrong refresh | Median between-call time | Preceded by preview |
|---|---:|---:|---:|---:|
| Fixation icon | 215 | 52 | 1.78 ms | 215 |
| Face or house | 216 | 17 | 0.79 ms | 49 |
| Blank | 216 | 13 | 0.77 ms | 43 |
| Other calls within trials | 34,820 | 1,640 | 0.10 ms | 9,106 |

The setup refresh, keyboard handling and orientation and block checks
come before fixation. Each phase also calls LightPatchOn. These operations
change the time at which work reaches Metal. They cannot explain all
the errors. All 17 wrong image stamps had a 20 ms gap between confirmed
drawables. In those cases Metal committed the image a median **2.82 ms
before** the preceding drawable appeared. Correct estimates had a median
lead of **2.28 ms**. A fixed extra margin would shift many correct stamps.
The recordings cannot identify a specific compositor process or GPU cause.

Among the other within-trial predictions, 1,139 of 9,106 immediately after
a preview update were wrong, compared with 501 of 25,714 otherwise.
The preview schedule is tied to the loop and that association alone
does not identify a cause. Two separate 36-trial probes used the first
RCT1 order with the same materials and simulated operator.

- Suppressing preview flips for the task still gave 11 wrong markers
  out of 108 at 94.58 Hz. The preview window remained open.
- Buffering the three markers with on_next_refresh gave 108 confirmations
  at 91.39 Hz. The presenter's synchronous capture drained the preceding
  frame and waited for the new one. All 108 transitions had a long
  interval on both sides. The rest of the trial was asynchronous.

## Queuing the static trial

FaceERP 5 uses the existing PlaySequence path. It captures the three
images with and without the sensor patch, rounds the requested durations
to refresh counts and attaches an event to each of the three epochs.
A late frame can shorten an epoch as the queue recovers phase. The trial
uses the actual displayed slot order and keeps the last draw as the
offset. Measure the full image exposure from onset_face to onset_blank.
The nominal 500 ms corresponds to 50 refreshes. The last draw usually
occurs after 49 refreshes. This matters when pooling versions.

The task retains the original loop on PTB, with participant gaze or face
overlays, and with active EEG heartbeats. The queued path requires an
immediate preview and a separate detectable light pulse per phase when
the patch is enabled. The operator can interrupt playback through the
existing PlaySequence abort path. The trial has no gaze-dependent branching.

## Six blocks on the same laptop

The [paired trial table](evidence/faceerp-timing.csv) contains 216 trials
per condition. Timing errors are event time minus confirmed onset in ms.
Dispatch delays use the start of the log relay call minus confirmed onset.

| Measure | FaceERP 4 | FaceERP 5 candidate |
|---|---:|---:|
| Wrong phase stamps out of 648 | 82 | 0 |
| Wrong image stamps out of 216 | 17 | 0 |
| Median log dispatch relative to image onset | −8.73 ms | +1.07 ms |
| Within-trial updates/s | 95.39 | 98.69 |
| Within-trial intervals over 15 ms | 1,694 / 35,253 | 463 / 35,484 |
| Median setup refresh to first icon | 10.00 ms | 50.01 ms |
| Mean image onset to next image onset | 1,836.58 ms | 1,806.76 ms |
| Median exposure until blank | 520.10 ms | 500.09 ms |

The candidate showed 194 images for 50 refreshes, 13 for 49 and nine
for 51. The earlier counts were 10 at 51, 179 at 52 and 27 at 53.
These exposures differ materially between versions. Preparing the
composites added time before fixation. The shorter phases offset that
cost in this rehearsal. The task still calls RefreshDisplay for the
initial grey setup screen. Eight of 216 such estimates were early.
No phase marker depends on those estimates.

All 216 row schemas, event payloads, trial assignments, orientations,
stimulus files and requested durations matched the earlier run. Native
texture codes, patch rises, returned onset and last-draw timestamps
agreed across the queued trials. These are recorded presentation checks.
They do not measure the physical luminance of the display.

The six-block candidate (entry hash fd80eaad…) bypassed LightPatchOn,
so the tracker lacked its separate lightpatch topic. The final version
(7d7672b5…) appends those records after playback with the confirmed
timestamps. Use timestamp and trial identity for their order. Repeating
the first 36 trials gave 98.60 Hz and all 108 phase markers and 108
lightpatch records matched. Both builds report faceerp.0005_20261215.

## Checks and reproduction

Run manual_master_timing in rct1 mode with selection [1 4 7 10 13 16]
and the staged companion tasks. Use a fresh destination, the original
study materials and the 100 Hz Metal setup. After shutdown run
[reviewRCTFaceERP](../tests/metal/reviewRCTFaceERP.m) on that folder.
The script checks the native sequence of Metal confirmations, log markers
and patch state in TE. It counts updates from the first icon through the
last blank draw. Icon-to-icon and image-to-image intervals include the
gap between trials, excluding block boundaries. The original run included
the other RCT1 tasks between blocks. The follow-up selected only FaceERP.

This comparison used the log relay and simulated gaze. No participant,
optical recording, EEG device or physical trigger was involved. A correct
event stamp here establishes agreement with Metal's presentedTime.
