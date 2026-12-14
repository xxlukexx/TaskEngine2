classdef teGen2020Probe < tePresenter
% Run the ET battery without an operator and report trial progress.
    properties
        ProgressFile = ''
        TrialCount = 0
        Total = 0
        Deadline = inf
        SkipVideos = false
        PendingPrompt = ''
    end
    methods
        function obj = teGen2020Probe(reg)
            obj@tePresenter(reg, 'adult');
        end

        function AddLog(obj, varargin)
        % Report the actual trial onsets emitted by ExecuteList.
            AddLog@tePresenter(obj, varargin{:});
            if numel(varargin) >= 6 && isequal(varargin{4}, 'trial_change') && ...
                    isequal(varargin{6}, 'trial_onset') && ~isempty(obj.ProgressFile)
                obj.TrialCount = obj.TrialCount + 1;
                obj.Deadline = GetSecs + 240;
                file = fopen(obj.ProgressFile, 'a', 'n', 'UTF-8');
                fprintf(file, 'Trial %d/%d %s\n', obj.TrialCount, obj.Total, varargin{2});
                fclose(file);
            end
        end

        function KeyFlush(obj)
        % Schedule Tab only at a task's own post-flush gate. The optional
        % video skip follows fixation and movie startup. Avoid sending a
        % response during an earlier fixation or the following trial.
            KeyFlush@tePresenter(obj)
            stack = dbstack;
            if numel(stack) < 2, return, end
            atSpeechPrompt = strcmp(stack(2).name, 'speechpic_trial');
            inVideo = strcmp(stack(2).name, 'video_trial');
            if atSpeechPrompt || (obj.SkipVideos && inVideo)
                obj.StopKeyboardReplay()
                seconds = [.25; .35];
                role = ["default"; "default"];
                key = ["Tab"; "Tab"];
                down = [true; false];
                obj.StartKeyboardReplay(table(seconds, role, key, down));
                obj.PendingPrompt = stack(2).name;
            end
        end

        function KeyUpdate(obj)
        % Stop a stalled test without turning the timeout into a response.
            if GetSecs > obj.Deadline
                obj.Deadline = inf;
                error('teGen2020Probe:Timeout', 'Trial exceeded the test timeout.')
            end
            KeyUpdate@tePresenter(obj)
            % Record delivery before a blanking flip can clear the poll.
            if ~isempty(obj.PendingPrompt)
                [pressed, when] = obj.KeyPressed('Tab');
                if pressed
                    obj.AddLog('source', 'teGen2020Probe', 'topic', 'synthetic_tab', ...
                        'data', obj.PendingPrompt, 'getsecstime', when)
                    obj.PendingPrompt = '';
                end
            end
        end
    end
end
