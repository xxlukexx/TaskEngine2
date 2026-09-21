classdef tePresenterGapAudioProbe < tePresenter
% Diagnostic-only instrumentation; all playback delegates to tePresenter.
    properties
        ABLabel = ''
        ABMode = ''
        ABTrial = 0
        ABDeadline = inf
        ABEvents = struct([])
        ABTriggers = struct([])
    end
    methods
        function obj = tePresenterGapAudioProbe
            obj@tePresenter('adult');
        end
        function PlayStim(obj, stim, varargin)
            if ischar(stim), stim = obj.Stim(stim); end
            if ~stim.isSound
                PlayStim@tePresenter(obj, stim, varargin{:});
                return
            end
            entry = struct('mode', obj.ABMode, 'trial', obj.ABTrial, ...
                'sound', stim.Name, 'requestedPosition', stim.CurrentTime, ...
                'backendBefore', Screen('GetMovieTimeIndex', stim.SoundPtr), ...
                'playingBefore', stim.Playing, 'time', teGetSecs, ...
                'cachedAfterPlay', NaN, 'backendAfterPlay', NaN);
            PlayStim@tePresenter(obj, stim, varargin{:});
            entry.cachedAfterPlay = stim.CurrentTime;
            entry.backendAfterPlay = Screen('GetMovieTimeIndex', stim.SoundPtr);
            obj.ABTriggers = [obj.ABTriggers; entry];
            fprintf('[AB] SOUND %s trial=%d %s cachedBefore=%.6f cachedAfterPlay=%.6f backend=%.6f\n', ...
                entry.mode, entry.trial, entry.sound, entry.requestedPosition, ...
                entry.cachedAfterPlay, entry.backendAfterPlay);
        end
        function when = SendEvent(obj, event, varargin)
            when = SendEvent@tePresenter(obj, event, varargin{:});
            if ischar(event) && startsWith(event, 'GAP_')
                entry = struct('mode', obj.ABMode, 'trial', obj.ABTrial, ...
                    'event', event, 'time', when);
                obj.ABEvents = [obj.ABEvents; entry];
                fprintf('[AB] EVENT %s trial=%d %s\n', ...
                    obj.ABMode, obj.ABTrial, event);
            end
        end
        function [flipTime, flipTimeLocal] = RefreshDisplay(obj, varargin)
            if ~isempty(obj.ABLabel)
                Screen('TextSize', obj.WindowPtr, 36);
                DrawFormattedText(obj.WindowPtr, obj.ABLabel, 'center', 35, [255 255 255]);
            end
            [flipTime, flipTimeLocal] = RefreshDisplay@tePresenter(obj, varargin{:});
            if obj.KeyPressed('ESCAPE') || obj.KeyPressed('q')
                error('manual_gap_replay:Aborted', 'Listener aborted the test.');
            end
            if GetSecs > obj.ABDeadline
                error('manual_gap_replay:Timeout', 'Timed out waiting for mouse gaze or listener input.');
            end
        end
    end
end
