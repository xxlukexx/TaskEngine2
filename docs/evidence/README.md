# Evidence register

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
