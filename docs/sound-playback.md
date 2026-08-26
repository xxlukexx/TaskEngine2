# Sound playback

`pres.PlayStim(sound)` starts a GStreamer `SOUND` stimulus from zero on every
call, including when it is already playing, has finished naturally, was stopped,
or was closed and prepared again. Tasks do not need to rewind sounds themselves.
This fixes repeated triggers silently seeking to the previous end-of-file position.

Movies keep their existing default: `pres.PlayStim(movie)` uses `CurrentTime`.
PsychPortAudio `SHORTSOUND` playback is unchanged.

To deliberately resume a GStreamer sound or movie, or play from a chosen position:

```matlab
pres.StopStim(stim);
pres.PlayStim(stim, false);       % Resume from cached CurrentTime.

pres.StopStim(stim);
stim.CurrentTime = 0.5;
pres.PlayStim(stim, false);       % Start at 0.5 seconds.

pres.PlayStim(stim, true);        % Explicitly restart a sound or movie.
```

The optional `restart` argument must be a logical scalar (`true` or `false`).
Existing code that intentionally resumes sounds must now pass `false`.
`StopStim`, looping, volume, playback rate and resource cleanup are unchanged.

## Manual regression checks

In a fresh MATLAB session configured for Task Engine and Psychtoolbox, run
`tests/manual_sound_replay.m` with action `regression`, a short WAV file and an
existing output directory. This exercises the real presenter and GStreamer,
asserting cached/backend positions after natural completion, explicit stop,
mid-play retrigger, close/prepare, automatic preparation, name lookup, resume,
and explicit seek. It also checks invalid restart arguments.

`tests/manual_gap_replay.m` accepts `regression` to run two groups of three
unchanged GAP trials using mouse-as-gaze. Both groups call the original
`gap_trial`; the rewind variant is not executed. Sound handles are reopened
between groups. Results verify all 18 sound triggers, matched sound selection
and six gaze-triggered rewards. The original GAP source and adult assets must
be supplied separately. Listen to confirm audibility; backend logs alone do
not prove the speakers produced sound.

These windowed diagnostics skip synchronization tests and do not validate
latency, eye-tracker hardware, or the full BIO_PRE battery/session lifecycle.
