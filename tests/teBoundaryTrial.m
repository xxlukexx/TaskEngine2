function vars = teBoundaryTrial(varargin)
% Capture the transition flag while the real task movie should be open.
    [pres, vars, task] = teReadyForTrial(varargin{:});
    movie = pres.Stim(vars.task);
    assert(movie.isPrepared && movie.Prepared)
    vars.changing = task.NextTaskWillChange;
    vars.number = task.TrialNo;
    if pres.RepeatOnce
        pres.RepeatOnce = false;
        task.TrialEndAction = 'repeat';
    else
        task.TrialEndAction = 'continue';
    end
end
