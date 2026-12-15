classdef teMasterTimingProbe < tePresenter
% Supply a synthetic operator for the master task timing checks. Restrict
% input to the prompt or trial that is meant to receive it.
    properties
        TaskName = ''
        Deadline = inf
        Tabs = 0
        SpeechPrompt = false
        SpeechTabTime = nan
        TactileTabTime = nan
        AudioReady = false
        WaitForAudio = false
        GapPlayback = zeros(0,2)
    end

    methods
        function obj = teMasterTimingProbe
            obj@tePresenter('adult');
        end

        function PlayStim(obj, stim, varargin)
        % GAP starts the reward sound before submitting the reward image.
        % Time the original call without querying or changing playback.
            start = GetSecs;
            PlayStim@tePresenter(obj, stim, varargin{:});
            finish = GetSecs;
            if strcmp(obj.TaskName,'gap')
                obj.GapPlayback(end+1,:) = [start finish];
            end
        end

        function KeyFlush(obj)
        % A movie has finished loading when it flushes its own keyboard.
            KeyFlush@tePresenter(obj)
            stack = dbstack;
            if numel(stack)<2, return, end
            caller = stack(2).name;
            if strcmp(caller,'image_trial'), obj.SpeechPrompt = false; end
            if strcmp(caller,'video_trial')
                obj.Keys('Tab',1.5,'default')
            elseif strcmp(caller,'image_trial') && ...
                    ismember(obj.TaskName,{'breakimg','speechpic','static_social'})
                obj.Keys('Tab',1.5,'default')
            elseif strcmp(caller,'consat_trial')
                obj.Keys('Tab',.25,'operator')
            elseif strcmp(caller,'speechpic_trial')
                obj.SpeechPrompt = true;
                obj.Keys('Tab',.25,'default')
            elseif strcmp(caller,'foodpref_trial')
                obj.Keys('f',.20,'participant')
            end
        end

        function Keys(obj, name, onsets, keyboard)
        % Give each key a down and up transition on the local replay clock.
            obj.StopKeyboardReplay()
            seconds = reshape([onsets; onsets+.10],[],1);
            key = repmat(string(name),numel(seconds),1);
            role = repmat(string(keyboard),numel(seconds),1);
            down = repmat([true;false],numel(onsets),1);
            obj.StartKeyboardReplay(table(seconds,role,key,down))
        end

        function EEGSync(obj)
        % Legacy singing expects a hardware sync method absent in TE2.
        % Mark the simulated synchronisation explicitly and play operator keys.
            assert(strcmp(obj.TaskName,'singing'))
            obj.SendEvent('SIMULATED_EEG_SYNC')
            seconds = [.25;.40;.85;1;1.45;1.60;2.1;2.25];
            role = repmat("default",8,1);
            key = repelem(["1!";"2@";"3#";"ESCAPE"],2);
            down = repmat([true;false],4,1);
            obj.StartKeyboardReplay(table(seconds,role,key,down))
        end

        function when = SendEvent(obj,event,varargin)
        % Schedule participant responses from task prompts, independent of
        % media loading time and the preceding animation's frame rate.
            when = SendEvent@tePresenter(obj,event,varargin{:});
            if strcmp(obj.TaskName,'fleetingfilms') && ischar(event)
                if strcmp(event,'FLEETINGFILMS_ADJECTIVE_ONSET')
                    obj.Keys('Space',.25,'participant')
                elseif strcmp(event,'FLEETINGFILMS_RESP_PROMPT_ONSET')
                    obj.Keys('1',.25,'participant')
                end
            end
        end

        function [pressed,when,duration] = KeyPressed(obj,key)
        % Also check timeouts in tasks using RefreshDisplay('noKeyUpdate').
            if GetSecs > obj.Deadline
                obj.Deadline = inf;
                error('TE:ReplayTimeout','Trial exceeded the response limit.')
            end
            if nargin<2, key = []; end
            [pressed,when,duration] = KeyPressed@tePresenter(obj,key);
            % Tactgate polls both in its wait loop and during refresh.
            % Deliver each replayed Tab once, whichever poll received it.
            if isfinite(obj.TactileTabTime) && strcmpi(key,'Tab')
                pressed = true;
                when = obj.TactileTabTime;
                duration = GetSecs - when;
                obj.TactileTabTime = nan;
            end
            % The master speechpic prompt polls twice before testing Tab.
            % Keep its replayed start press visible up to the image flush.
            if obj.SpeechPrompt && isfinite(obj.SpeechTabTime) && strcmpi(key,'Tab')
                pressed = true;
                when = obj.SpeechTabTime;
                duration = GetSecs - when;
            end
        end

        function KeyUpdate(obj)
        % A timeout is a test failure, never a participant response.
            if GetSecs > obj.Deadline
                obj.Deadline = inf;
                error('TE:ReplayTimeout','No response or trial end within the test limit.')
            end
            % These four trials open a separate PortAudio stream and
            % wait for Tab before playing. Only attenuate the test stream.
            if obj.WaitForAudio && ~obj.AudioReady && ...
                    PsychPortAudio('GetOpenDeviceCount')==1
                PsychPortAudio('Volume',0,.015);
                assert(abs(PsychPortAudio('Volume',0)-.015)<.001)
                obj.AudioReady = true;
                obj.Keys('Tab',.30,'default')
            end
            KeyUpdate@tePresenter(obj)
            if ~isempty(obj.TaskName) && obj.KeyQuery('Tab','prKB_lastPress')
                obj.Tabs = obj.Tabs + 1;
                if obj.SpeechPrompt
                    [~,obj.SpeechTabTime] = obj.KeyQuery('Tab','prKB_lastPress');
                elseif strcmp(obj.TaskName,'tactgate')
                    [~,obj.TactileTabTime] = obj.KeyQuery('Tab','prKB_lastPress');
                end
            end
        end
    end
end
