classdef teGen2020Probe < tePresenter
% Run the ET battery without an operator and report trial progress.
    properties
        ProgressFile = ''
        TrialCount = 0
        Total = 0
        Deadline = inf
        SkipVideos = false
        SkipSpeech = false
        TracePlayback = false
        Playback = cell(0,3)
        PendingPrompt = ''
    end
    methods
        function obj = teGen2020Probe(reg)
            obj@tePresenter(reg, 'adult');
        end

        function PlayStim(obj, varargin)
        % Bound playback setup in short diagnostics. These are command
        % times only. SilentMode still starts the backend with zero volume.
            if ~obj.TracePlayback
                PlayStim@tePresenter(obj,varargin{:})
                return
            end
            start = GetSecs;
            PlayStim@tePresenter(obj,varargin{:})
            finish = GetSecs;
            obj.Playback(end+1,:) = {obj.CurrentTrialGUID,start,finish};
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
            % Speechpic needs a second Tab inside its nested 60 s image.
            inSpeechImage = numel(stack) >= 3 && strcmp(stack(2).name, 'image_trial') ...
                && strcmp(stack(3).name, 'speechpic_trial');
            if atSpeechPrompt || (obj.SkipVideos && inVideo) || (obj.SkipSpeech && inSpeechImage)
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
