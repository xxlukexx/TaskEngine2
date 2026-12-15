classdef teEyeTracker_replay < teEyeTracker
% Present scheduled gaze samples through TE's normal gaze buffer and AOIs.
% Attach the tracker before starting a trial, then call StartReplay with
% a table of seconds, x and y, or seconds and a 33-column TE gaze matrix.
% Coordinates refer to the full display before any window limits.

    properties (SetAccess = private)
        Finished = true
        StartTime
    end

    properties (Access = private)
        prFollower
        prDue
        prGaze
        prNext = 1
    end

    methods
        function obj = teEyeTracker_replay(sampleRate)
        % The nominal rate is for task calculations. The trace sets the times.

            obj = obj@teEyeTracker('replay');
            if nargin < 1
                sampleRate = 60;
            end
            validateattributes(sampleRate, {'numeric'}, {'scalar', 'real', 'positive', 'finite'})
            obj.SampleRate = double(sampleRate);
            obj.Notepad.Replay = struct('GetSecs', {}, 'TESeconds', {}, 'Samples', {});
            obj.Initialise()
        end

        function Initialise(obj)
        % Like mouse gaze, all three saved timestamps use TE seconds.

            obj.prET2GS_offset = 0;
            obj.prET2GS_scale = 1;
            obj.Valid = true;
        end

        function FollowAOIs(obj, latency, dwell, jitter)
        % Select online AOI following before the first gaze poll.
        % The defaults are test settings, not estimates of participant behaviour.

            if nargin < 2, latency = .18; end
            if nargin < 3, dwell = .45; end
            if nargin < 4, jitter = 0; end
            if ~isempty(obj.StartTime) || ~isempty(obj.prFollower)
                error('teEyeTracker_replay:Mode', 'Choose one gaze source for this tracker.')
            end
            obj.prFollower = teAOIFollower(latency, dwell, jitter);
            obj.Finished = false;
            obj.Notepad.FollowAOIs = struct('Latency', latency, 'Dwell', dwell, 'Jitter', jitter);
        end

        function startTime = StartReplay(obj, samples, startTime)
        % Anchor a trace to a flip, keyboard replay or other GetSecs event.
        % A subsequent trace can follow a completed one in the same session.

            if ~obj.Finished
                error('teEyeTracker_replay:Pending', 'The previous trace still has pending samples.')
            end
            if ~istable(samples) || ~ismember('seconds', samples.Properties.VariableNames)
                error('teEyeTracker_replay:Time', 'Supply a table with a seconds column.')
            end
            seconds = samples.seconds;
            validateattributes(seconds, {'double'}, ...
                {'column', 'nonempty', 'real', 'finite', 'nonnegative', 'increasing'})

            names = samples.Properties.VariableNames;
            hasXY = ismember({'x', 'y'}, names);
            if ismember('gaze', names) && ~any(hasXY)
                gaze = samples.gaze;
                validateattributes(gaze, {'double'}, {'real', 'size', [height(samples), 33]})
                if ~all(ismember(gaze(:, [4 19]), [0 1]), 'all')
                    error('teEyeTracker_replay:Validity', 'Supply 0 or 1 for each gaze validity flag.')
                end
            elseif all(hasXY) && ~ismember('gaze', names)
                validateattributes(samples.x, {'double'}, {'real', 'column'})
                validateattributes(samples.y, {'double'}, {'real', 'column'})
                gaze = teConvertGaze([samples.x samples.y], seconds, 'xyt', 'taskengine2');
            else
                error('teEyeTracker_replay:Columns', 'Supply either x and y or one gaze matrix.')
            end
            if any(isinf(gaze(:, [2 3 17 18])), 'all')
                error('teEyeTracker_replay:Coordinates', 'Use NaN for missing gaze coordinates.')
            end

            % Convert the origin once. Polling late must not move the sample
            % times or change the spacing between successive observations.
            if nargin < 3 || isempty(startTime)
                startTime = GetSecs;
            end
            validateattributes(startTime, {'double'}, {'scalar', 'real', 'positive', 'finite'})
            due = startTime + seconds;
            origin = teGetSecs(startTime);
            time = origin + seconds;
            if any(~isfinite(time)) || any(diff(time) <= 0) || any(diff(due) <= 0) || ...
                    (~isempty(obj.prBufferLastUpdate) && time(1) <= obj.prBufferLastUpdate)
                error('teEyeTracker_replay:Overlap', 'Replay times must advance at TE clock precision.')
            end

            gaze(:, [1 32 33]) = [time time time];
            obj.prGaze = gaze;
            obj.prDue = due;
            obj.prNext = 1;
            obj.StartTime = startTime;
            obj.Finished = false;
            obj.Notepad.Replay(end+1) = struct('GetSecs', startTime, ...
                'TESeconds', origin, 'Samples', height(samples));
        end

        function time = LatestSampleTE(obj)
        % Latest delivered sample before drawing, not evidence of fixation.
            time = obj.prBufferLastUpdate;
            if isempty(time), time = nan; end
        end

        function gaze = UpdateGaze(obj, pollTime)
        % Deliver every due sample once. A gap in the trace stays empty.
        % Tests may supply a fixed GetSecs time to exercise exact boundaries.

            gaze = [];
            if obj.Finished
                return
            end
            if nargin < 2
                pollTime = GetSecs;
            end
            if ~isempty(obj.prFollower)
                [xy, time] = obj.prFollower.Samples(obj.AOIs, obj.SampleRate, teGetSecs(pollTime));
                if isempty(time)
                    return
                end
                % Targets use task coordinates. Convert to full display
                % coordinates before normal storage applies window limits.
                if obj.prWindowLimitEnabled
                    scale = obj.prWindowSize ./ obj.prMonitorSize;
                    xy = .5 + (xy - .5) .* scale;
                end
                gaze = teConvertGaze(xy, time, 'xyt', 'taskengine2');
                gaze = obj.StoreNewGaze(gaze);
                obj.prBufferLastUpdate = time(end);
                return
            end

            first = obj.prNext;
            if pollTime < obj.prDue(first)
                return
            end
            last = first;
            while last < numel(obj.prDue) && obj.prDue(last + 1) <= pollTime
                last = last + 1;
            end

            % StoreNewGaze applies window limits. Return the same coordinates
            % so online AOI decisions agree with the saved gaze rows.
            gaze = obj.StoreNewGaze(obj.prGaze(first:last, :));
            obj.prBufferLastUpdate = gaze(end, 1);
            obj.prNext = last + 1;
            obj.Finished = last == numel(obj.prDue);
        end

        function success = ComputeCalibration(~)
        % Synthetic input needs no physical calibration.
            success = true;
        end
    end

    methods (Hidden, Access = protected)
        function AddAOI_Listener(obj, ~, event)
        % Adding an AOI polls the tracker. Give existing active AOIs any
        % samples due at that poll before seeding the new AOI with history.

            added = obj.AOIs(event.Data);
            gaze = obj.UpdateGaze();
            if ~isempty(gaze)
                for k = 1:obj.AOIs.Count
                    area = obj.AOIs.Items{k};
                    if area ~= added && area.Active
                        area.ReceiveGaze(gaze);
                    end
                end
            end
            if added.ResetOnsetWhenAddedToEyeTracker
                added.Reset(added.Active)
            end
            added.ReceiveGaze(obj.GetGaze());
        end
    end
end
