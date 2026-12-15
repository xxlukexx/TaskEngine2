# Evidence register

## 15 December 2026 one frame ahead

See the [methods and comparison](../async-metal.md) for the paired
[master](async-master.csv), [GEN2020](async-gen.csv) and
[RCT1](async-rct.csv) rehearsals. Early and Late count task returns
that differ from drawable confirmation by more than 5 ms. Queued counts
are separate. [GAP](async-gap.csv) includes both recorded and confirmed
SRT. [FaceERP](async-faceerp.csv) separates first-to-last stimulus draws
from first stimulus to blank. [VSSR](async-vssr.csv) uses confirmations.

The [FaceERP follow-up](../faceerp.md) compares the same 216 trials with
[queued playback](faceerp-timing.csv). The original is the FaceERP subset
of RCT1797363903048. The candidate is QueueSix1797366042028 under
FaceTiming1797365690294. The final light-patch log check is
FinalFace1797366488810. NextIconMs and NextImageMs are missing at each
block end. Negative errors and dispatch delays mean early.

## 15 December 2026 v1 alpha

[Master tasks](alpha-master.csv) records the original comparison flags
for each fixture. Interpret SameEvents and SameFields only when Checked
is true. SameFields compares names and MATLAB classes. Read the
[rehearsal notes](../v1-alpha.md) before interpreting a difference.
[RCT1](alpha-rct-vssr.csv) lists the 54 queued trials from reported Metal
times. The earlier optical results are separate measurements.

[Development handover](../index.md) · [Timing design](../timing-architecture.md) · [Task compatibility](../task-compatibility.md)

All entries below are from 14 December 2026. The tracked CSV files contain
bench measurements and source metadata. Original recordings, traces, study
tasks, assets and build products remain outside Git. Folder names below are
lookup keys in the original task-engine workspace or the Mac's native build.

## Native internal runs

The M1 Pro used a single 14.2-inch panel, nominally 120 Hz, with two TE
windows. MATLAB reported `MACA64` and PTB reported 64-bit ARM. The
[build record](../native-development.md#build-record) identifies the libraries.

| Local folder under `ptb-native` | Result |
|---|---|
| `trial1797269717706` | Internal keyboard and original frame timing unit test passed after enabling the plain MATLAB input permission. |
| `trial1797269954521` | Original checkout failed at `cellfun(@delete, obj.Log)` during shutdown. |
| `trial1797270012411` | Original checkout logged 120 frames. Cleanup used `CloseWindow` and an explicit `Screen('CloseAll')`. |
| `devTest1797270555483` | Development launcher and six unit tests passed. Original rendering check logged 120 preview requests. |
| `shutdownBefore1797270740840` | New regression check on `dev-v1` reproduced the struct deletion error with both windows open. |
| `shutdownAfter1797270789918` | With fix `8767aad`, shutdown released the presenter and PTB windows before fallback cleanup. 120 image submissions, 120 preview requests and ten passing unit tests. |

The later housekeeping checks used the same native setup.

| Local folder under `ptb-native` | Result |
|---|---|
| `housekeepingBefore1797271732578` | Reproduced the three diagnostic errors, warning suppression, missing `teLogItem` check and repeated shutdown path. A forced constructor failure already left no visible splash on this Mac. |
| `housekeepingAfter1797271824210` | All 14 unit tests passed. Checked startup failure and success, warning state, `SelfTest`, repeated shutdown with live windows and 120 image frames. |

Compared with `shutdownAfter1797270789918`, the new run preserved all 40
timing column names and their order. `FirstInBlock`, `BufferedStimuli`,
`PreviewSyncLevel` and `LightPatchWhite` matched on every row. The two runs
had different clocks and neither involved a full participant session.

Check `matlab.log` for each run and `run/frames.csv` and `run/check.mat` for the
successful development runs. Both windows reported synchronization failures.
The internal test used silent mode. It cannot establish physical onset,
external pacing, sound or movie playback, eye tracking or task equivalence.

### Resource management checks

All runs used the internal display and the native build above. The baseline
was `31c47be`. The [test instructions](../native-development.md#checking-resource-cleanup)
describe what the fixtures measure.

| Local folder under `ptb-native` | Result |
|---|---|
| `resourcesReference1797272310656` | Before cleanup, 50 additions with two child properties retained 102 handles. After shutdown priority was 9, ConserveVRAM was 256 and the default keyboard queue remained reserved. The explicit relay flush produced 58 log entries. |
| `resourcesBaseline1797272248354` | Before cleanup, omitting the explicit relay flush produced 51 log entries. |
| `resourcesSentinel1797272832414` | A forced constructor error after keyboard setup restored the queue and preferences. A failed window setup recovered. An unrelated PTB window survived shutdown. |
| `resourcesSchematic1797272920558` | Intermediate build left one extra texture after closing a schematic movie. |
| `resourcesDisplays1797272985020` | With the fix, PTB reported 82 handles in schematic mode and 50 in composite mode in each of three cycles, including the unrelated window. Only that window survived shutdown. A separate video stamp released its QR texture. |
| `resourcesFinal1797273068673` | All 15 unit tests passed. The 120-frame run matched the previous timing schema and four state fields. PTB again reported sync failures on both windows. See `matlab.log`, `native/frames.csv`, `run/measurements.mat` and `deferred/measurements.mat`. |

The three synthetic trials used a fixed sample vector including a missing
value, a response and two events per trial. With an explicit flush the saved
tracker retained all 58 rows, including SYNC and the six events with known
timestamps. Without it the same 51 rows were saved before and after, missing
the seven pending events. Both comparisons matched on log fields and order,
list fixture, event registry and the four frame-state variables across 60
rows and 40 timing columns. macOS renumbered the same internal keyboard
from 16 to 14. The active device matched the discovered device each time.
The tests did not compare absolute clocks.
Reopening now avoids duplicate preparation and scaling messages in the setup
log. No study or participant data were used.

### Deferred event checks

The source was the GEN2020 lab working copy of `tePresenter.m`, not the
older `8cbb267` commit in that checkout. Only the `FlushBuffer` change was
ported. [Reproduction steps](../native-development.md#checking-deferred-events)
use the same native Mac setup as the resource checks.

- `resourcesFlushBefore1797273969563` on `00d8d16` had six presenter rows
  but five on disk. The first event was missing from the fast save.
- `resourcesFlushAfter1797274033578` retained one, one and two events
  on successive fast saves. The reloaded log matched the presenter each time.
  The 15 unit tests and 120-frame rendering check passed. PTB sync warnings
  remain and no physical timing or EEG delivery was measured.
- Compared with `resourcesFinal1797273068673/deferred`, the new deferred
  session preserved the 51 original rows in order and appended SYNC and six
  fixation events after `session_offset`. Their payloads and six fixed times
  matched the explicit flush. Run clocks and device indices can vary.
  The explicit flush comparison matched all 58 rows, the list fixture,
  registered events, 40 timing columns and four frame-state variables.
  These synthetic trials did not exercise real task GUID assignment.

## Historical external runs

M1 Pro, MATLAB R2021a, PTB 3.0.18, U34E2M external monitor, Pixel 9 Pro at
240 fps. The counter and RCT1 tests used different stimuli. These were
diagnostic replays without participants. The 60 Hz comparisons had PTB sync
warnings. No site configuration has been qualified by these results.

| Run key | Local folder | Setup and published summary |
|---|---|---|
| Counter | `20261214_150324` | [100 Hz counter](counter-100Hz.csv), blocking then immediate |
| 1 | `rct60_1797262440970` | [60 Hz RCT1](RCT1-60Hz.csv), blocking first, alignment calibration |
| 2 | `rct60_1797262718844` | [60 Hz RCT1](RCT1-60Hz.csv), reversed order |
| Paired | `rctpaired_1797263599445` | [Display comparisons](RCT1-displays.csv), both displays at 60 Hz and extra rendering controls |
| Sweep | `rctsweep_1797263793844` | [Display comparisons](RCT1-displays.csv), both at 60 Hz with a minimum submission gap |
| Native | `rctnative_1797264018203` | [Display comparisons](RCT1-displays.csv), laptop at 120 Hz and external at 60 Hz. The label describes the panel mode. MATLAB was R2021a. |

The [preview protocol](../../tests/preview_timing.md) explains the camera controls.
The first two RCT1 runs cover 24 trials. The next three cover 48 trials.
`Hz` is the intended stimulus frequency. `CameraHz` and `MatchedTEHz` use
the same matched icon onsets. `Pulses` counts the separate light patch.
`OffByHalfRefresh` counts intervals differing from the target by more than
8.33 ms in either direction. A trial mean can conceal irregular intervals.

[Clock errors](clock-errors.csv) retains the `Mode = all` rows from each
run's `clock_errors.csv`. Each row compares successive onset intervals with
the camera within a trial. `PTB` uses `StimSecs`. `Aligned` uses predicted
refreshes selected by the [alignment rule](../../tests/preview_timing.md#how-to-interpret-the-clocks).
`Patch` compares detected pulses with icon onsets and can have fewer pairs.
For pooled errors and classification counts, use the original `onsets.csv`
files as described in the [clock comparison](../timing-architecture.md#how-well-did-the-clocks-agree).
Exclude run 1 from follow-up estimates. Recompute percentiles across intervals
rather than averaging per-run percentiles. The pooled analysis used 3,436 pairs.

## Task audit

The [48-folder checklist](task_checks.csv) and [211-file inventory](source_inventory.csv)
come from `taskAudit_20261214_161111`. All 211 SHA-256 values were checked
against the saved task snapshot during consolidation. Use `source` relative
to the task root. A changed hash means the earlier review may no longer
describe the installed version. Counts are textual matches. The source
snapshot and original `audit.py` remain with the local audit.

## Adding evidence

For each new run, record the commit, task version, active backend, machine,
display configuration, sync policy, protocol, output location, failure cases
and measurement limits. Link a reviewed summary here. Preserve the original
rows separately. Never relabel an earlier benchmark as a result for a newer
stack.
