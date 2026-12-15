classdef tePresentationClock < handle
% Keep timing evidence separate from the study log and task variables.
% Targets and PTB timestamps use local GetSecs seconds. Fields ending in
% TE use teGetSecs seconds. A prediction is never a measured exposure.

    properties (SetAccess = private)
        Hz
        Interval
        Sequence = 0
        Origin = nan
        NextIndex = nan
        OutputFile
        Count = 0
        Active = false
        Setup
    end

    properties
        % Reserve this much time in addition to the observed preview cost.
        % Inf disables preview updates during the sequence.
        ReserveSecs (1,1) double {mustBeNonnegative} = .002
        PreviewCostSecs (1,1) double {mustBeNonnegative} = .003
    end

    properties (Access = private)
        displayRunning = false
        recentCost = 0
        rows
        owners
        dispatchRows
        eventCount = 0
        lastTrial = []
        lastTask = []
        ownerIndex = 0
    end

    methods
        function obj = tePresentationClock(hz, file, setup)
        % Supply the intended refresh rate independently of measured speed.
            validateattributes(hz, {'double'}, {'scalar','real','finite','positive'})
            obj.Hz = hz;
            obj.Interval = 1 / hz;
            if nargin == 1, return, end
            assert(~isfile(file) && endsWith(file, '.mat'), ...
                'Choose a new timing MAT file.')
            obj.Setup = setup;
            obj.OutputFile = file;
            obj.rows = nan(100000, 36);
            obj.dispatchRows = cell(1024, 7);
            obj.owners = cell(256, 2);
        end

        function StartDisplayLink(obj, displayID)
        % With multiple monitors require explicit physical display selection.
            obj.Setup.clockStatus = 'unavailable';
            if ~ismac || exist('teMacRefresh','file') ~= 3, return, end
            try
                displays = teMacRefresh('list');
                obj.Setup.displays = displays;
                if isempty(displayID)
                    if size(displays,1) ~= 1
                        obj.Setup.clockStatus = 'select display ID';
                        return
                    end
                    displayID = displays(1,1);
                end
                teMacRefresh('start', displayID);
                obj.displayRunning = true;
                obj.Setup.displayID = displayID;
                obj.Setup.clockStatus = 'recording';
            catch err
                obj.Setup.clockStatus = err.message;
                warning('TE:DisplayLink','%s',err.message)
            end
        end

        function BeginSequence(obj, reference)
        % Call after a known anchor flip. The first request is one refresh later.
            validateattributes(reference, {'double'}, {'scalar','real','finite','positive'})
            assert(~obj.Active, 'End the current sequence first.')
            obj.Sequence = obj.Sequence + 1;
            obj.Origin = reference;
            obj.NextIndex = 1;
            obj.Active = true;
        end

        function [target, when] = NextFlip(obj)
        % PTB presents at the first retrace after when.
            assert(obj.Active, 'No active sequence.')
            target = obj.Origin + obj.NextIndex * obj.Interval;
            when = target - obj.Interval / 2;
        end

        function allowed = PreviewFits(obj, nowSecs, target)
        % Leave the participant deadline clear even if the preview call blocks.
            expected = max(obj.PreviewCostSecs, obj.recentCost);
            allowed = nowSecs + expected + obj.ReserveSecs < target;
        end

        function ObservePreview(obj, seconds)
        % Retain unexpected stalls and decay the estimate as frames pass.
            obj.recentCost = max(obj.recentCost, seconds);
        end

        function Advance(obj, vbl)
        % A late return consumes refresh opportunities. Never skip a task draw
        % or issue a burst of catch-up calls. The task controls stimulus phase.
            assert(obj.Active && isfinite(vbl) && isscalar(vbl) && vbl > 0, ...
                'A finite local VBL timestamp is required.')
            obj.recentCost = .95 * obj.recentCost;
            observedIndex = round((vbl - obj.Origin) / obj.Interval);
            obj.NextIndex = max(obj.NextIndex, observedIndex) + 1;
        end

        function EndSequence(obj)
        % Later prompts, pauses and isolated updates have no implied deadline.
            obj.Active = false;
            obj.Origin = nan;
            obj.NextIndex = nan;
        end

        function Record(obj, task, trial, values, frameID, predicted)
        % Store one numeric row per participant flip, including block calls.
            if obj.ownerIndex == 0 || ~isequal(trial, obj.lastTrial) || ~isequal(task, obj.lastTask)
                obj.ownerIndex = obj.ownerIndex + 1;
                obj.lastTrial = trial;
                obj.lastTask = task;
                if isempty(task), task = ''; end
                if isempty(trial), trial = ''; end
                obj.owners(obj.ownerIndex,:) = {task,trial};
            end
            obj.Count = obj.Count + 1;
            if obj.Count > size(obj.rows,1)
                obj.rows(end+100000,1) = 0;
            end
            if nargin<5, frameID = 0; predicted = false; end
            returned = values(7);
            estimate = nan;
            if predicted
                estimate = values(5);
                values(5:7) = nan;
            end
            obj.rows(obj.Count,:) = [obj.ownerIndex, obj.Sequence * obj.Active, ...
                obj.NextIndex, values, frameID, returned, estimate, nan];
            if obj.Active
                obj.Advance(values(5))
            end
        end

        function Confirm(obj, frameID, shown)
        % Preserve the original conversion to TE time. Only measured
        % onsets belong in the columns used for cadence and gaze review.
            k = obj.Count;
            assert(k>0 && obj.rows(k,33)==frameID && isnan(obj.rows(k,8)) && ...
                isfinite(shown) && shown>0,'tePresenter:Unconfirmed', ...
                'Metal confirmation does not match the outstanding frame.')
            correction = shown - obj.rows(k,35);
            obj.rows(k,8:10) = [shown, shown, obj.rows(k,34)+correction];
            obj.rows(k,36) = 1000*correction;
        end

        function Dispatch(obj, task, trial, event, relay, when, started, finished)
        % A supplied event timestamp can refer to an earlier frame or to audio.
            if isempty(task), task = ''; end
            if isempty(trial), trial = ''; end
            obj.eventCount = obj.eventCount + 1;
            if obj.eventCount > size(obj.dispatchRows,1)
                obj.dispatchRows{end+1024,1} = [];
            end
            obj.dispatchRows(obj.eventCount,:) = {task,trial,event,relay,when,started,finished};
        end

        function Save(obj)
        % Stop the native clock before doing any analysis or disk I/O.
            samples = zeros(3,0);
            lost = 0;
            if obj.displayRunning
                [samples,lost] = teMacRefresh('stop');
                obj.displayRunning = false;
                obj.Setup.clockStatus = 'captured';
            end
            setup = obj.Setup;
            setup.refreshHz = obj.Hz;
            setup.reserveSecs = obj.ReserveSecs;
            setup.previewCostSecs = obj.PreviewCostSecs;
            setup.overflow = lost;
            setup.engineClock = 'GetSecs seconds';
            setup.eventClock = 'teGetSecs seconds';
            refresh = array2table(samples', 'VariableNames', ...
                {'CallbackSecs','NowSecs','OutputSecs'});
            frames = array2table(obj.rows(1:obj.Count,:), 'VariableNames', ...
                {'Owner','Sequence','TargetIndex','EntrySecs','SubmitSecs',...
                'SubmittedSecs','TargetSecs','VBLSecs','StimSecs','FlipTE',...
                'FinishedSecs','PreviewStartSecs','PreviewSubmitSecs',...
                'PreviewSubmittedSecs','PreviewReturnedSecs','BudgetSkipped',...
                'LightPatchWhite','BufferedStimuli','ReplaySampleTE','PollEndSecs',...
                'WhenSecs','Missed','Animating','FirstInBlock','DeliveredSampleTE',...
                'DrawStartSecs','CompositeStartSecs','MainWaitSecs','MainReturnedSecs',...
                'PreviewWaitSecs','FlipEndSecs','Beampos','MetalFrameID', ...
                'ReturnedTE','PredictionSecs','PredictionErrorMs'});
            labels = obj.owners(frames.Owner,:);
            frames.Task = string(labels(:,1));
            frames.TrialGUID = string(labels(:,2));
            dispatch = obj.dispatchRows(1:obj.eventCount,:);
            events = table(string(dispatch(:,1)), string(dispatch(:,2)), ...
                dispatch(:,3),dispatch(:,4),cell2mat(dispatch(:,5)), ...
                cell2mat(dispatch(:,6)),cell2mat(dispatch(:,7)), 'VariableNames', ...
                {'Task','TrialGUID','Event','Relay','EventTE','DispatchSecs','ReturnSecs'});
            assert(~isfile(obj.OutputFile), 'Timing output already exists.')
            save(obj.OutputFile,'setup','frames','events','refresh')
        end

        function delete(obj)
        % Also release the callback if startup or saving failed.
            if obj.displayRunning
                teMacRefresh('stop');
                obj.displayRunning = false;
            end
        end
    end
end
