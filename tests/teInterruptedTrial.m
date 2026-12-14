function vars = teInterruptedTrial(varargin)
% Model an auditory task publishing only the sounds that have started.
    % A successful legacy ECK call returns a table of results. An error
    % leaves the presenter with only the task's published variables.
    if nargin == 6
        pres = varargin{1};
        if strcmp(pres.CurrentVariables.Key, 'legacyError')
            pres.CurrentVariables.answer = 7;
            error('fixture:Interrupted', 'Stopped inside an ECK trial.')
        end
        vars.Headings = {'key', 'answer'};
        vars.Data = {'legacySuccess', 8};
        return
    end
    [pres, vars] = teReadyForTrial(varargin{:});
    key = vars.key;
    if strcmp(key, 'scalar')
        vars.answer = 42;
        error('fixture:Interrupted', 'Stopped after a response.')
    end

    % Only the first sound has an offset. The second is still playing.
    rows = repmat(struct(vars), 2, 1);
    rows(1).SoundNo = 1;
    rows(2).SoundNo = 2;
    rows(1).actual_offset = 101;
    rows(2).actual_offset = NaN;
    rows(1).ev_sound = 100;
    rows(2).ev_sound = 102;
    switch key
        case 'success'
            vars = rows;
            return
        case 'wrappedSuccess'
            vars = hstruct(rows);
            return
        case 'empty'
            pres.CurrentVariables = rows([]);
        case 'wrapped'
            pres.CurrentVariables = hstruct(rows);
        case 'fatal'
            pres.CurrentVariables = rows;
            error('tePresenter:EEGRelayFailure', 'Simulated marker failure.')
        otherwise
            pres.CurrentVariables = rows;
    end
    pres.SendEvent('AFTER_SNAPSHOT', 103);
    error('fixture:Interrupted', 'Stopped during the sound sequence.')
end
