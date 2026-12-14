classdef teAOIFollower < handle
% Generate synthetic gaze in task coordinates from the currently active AOIs.
% The newest active target attracts gaze first. With several targets the
% observer visits the rest in collection order, without knowing the answer.

    properties (SetAccess = private)
        Latency
        Dwell
        Jitter
    end

    properties (Access = private)
        prOnsets = []
        prFirstLook
        prFirstTarget
        prPosition = [.5 .5]
        prPreviousPoll = -inf
        prOrigin
        prNext = 0
        prRate
    end

    methods
        function obj = teAOIFollower(latency, dwell, jitter)
        % Times are in seconds. Jitter is a fraction of the AOI dimensions.

            validateattributes(latency, {'double'}, {'scalar','real','finite','nonnegative'})
            validateattributes(dwell, {'double'}, {'scalar','real','finite','positive'})
            validateattributes(jitter, {'double'}, {'scalar','real','finite','>=',0,'<',.5})
            obj.Latency = latency;
            obj.Dwell = dwell;
            obj.Jitter = jitter;
        end

        function [xy, time] = Samples(obj, areas, rate, nowTE)
        % Generate the samples due on the same regular TE clock as the mouse.

            if isempty(obj.prRate)
                obj.prRate = double(rate);
            elseif obj.prRate ~= rate
                error('teAOIFollower:Rate', 'Choose a fixed sample rate before following AOIs.')
            end
            [time, obj.prOrigin, last] = teGazeSampleTimes( ...
                obj.prOrigin, obj.prNext, obj.prRate, nowTE);
            xy = [];
            if isempty(time)
                return
            end

            % Observe the task at poll time. Never apply a new target to
            % samples from before its activation, even after a long pause.
            items = areas.Items;
            active = false(1, numel(items));
            for k = 1:numel(items)
                active(k) = items{k}.Active;
            end
            targets = items(active);
            onsets = zeros(1, numel(targets));
            for k = 1:numel(targets)
                onsets(k) = targets{k}.Onset;
            end
            if ~isequal(onsets, obj.prOnsets)
                obj.prOnsets = onsets;
                if ~isempty(targets)
                    newest = max(onsets);
                    obj.prFirstTarget = find(onsets == newest, 1, 'last');
                    % Removal of a fixation AOI can expose an older array.
                    if newest <= obj.prPreviousPoll
                        newest = nowTE;
                    end
                    obj.prFirstLook = newest + obj.Latency;
                end
            end

            % Hold the preceding location during the response latency.
            % With no target, return to centre for passive viewing.
            xy = repmat(obj.prPosition, numel(time), 1);
            if isempty(targets)
                xy(:) = .5;
            else
                looking = time >= obj.prFirstLook;
                visits = floor((time(looking) - obj.prFirstLook) / obj.Dwell);
                index = 1 + mod(obj.prFirstTarget - 1 + visits, numel(targets));
                rows = find(looking);
                for k = 1:numel(rows)
                    rect = reshape(targets{index(k)}.Rect, 1, 4);
                    centre = (rect(1:2) + rect(3:4)) / 2;
                    span = rect(3:4) - rect(1:2);
                    % Repeatable variation independent of the task RNG.
                    sample = obj.prNext + rows(k) - 1;
                    offset = obj.Jitter * sin(sample * [2.3 3.7]) .* span;
                    xy(rows(k), :) = centre + offset;
                end
            end
            obj.prPosition = xy(end, :);
            obj.prPreviousPoll = nowTE;
            obj.prNext = last + 1;
        end
    end
end
