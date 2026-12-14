classdef teKeyboardReplay < handle
% Replay one ordered table of key transitions on the PTB GetSecs clock.
% Poll returns the latest press and release per key, like KbQueueCheck.
% Held reads the state independently, like KbCheck.

    properties (SetAccess = private)
        StartTime
    end

    properties (Access = private)
        prTime
        prRole
        prCode
        prDown
        prNext = 1
    end

    methods
        function obj = teKeyboardReplay(events, startTime)
        % Resolve PTB names once before starting the replay clock.

            columns = {'seconds', 'role', 'key', 'down'};
            if ~istable(events) || ~all(ismember(columns, events.Properties.VariableNames))
                error('teKeyboardReplay:Columns', ...
                    'Supply a table with seconds, role, key and down columns.')
            end
            validateattributes(events.seconds, {'double'}, ...
                {'column', 'real', 'finite', 'nonnegative', 'nondecreasing'})
            validateattributes(events.down, {'logical'}, {'column'})
            for name = {'role', 'key'}
                values = events.(name{1});
                if ~(isstring(values) || iscellstr(values)) || ~iscolumn(values) || ...
                        any(ismissing(values)) || any(strlength(values) == 0)
                    error('teKeyboardReplay:Names', 'Supply one %s per event.', name{1})
                end
            end

            obj.prRole = string(events.role);
            obj.prDown = events.down;
            obj.prCode = zeros(height(events), 1);
            keys = string(events.key);
            names = KbName('KeyNames');
            for k = 1:height(events)
                code = find(strcmpi(names, keys(k)));
                if ~isscalar(code) || code > 256
                    error('teKeyboardReplay:Key', 'Unknown or ambiguous key at row %d.', k)
                end
                obj.prCode(k) = code;
            end

            if nargin < 2 || isempty(startTime)
                startTime = GetSecs;
            end
            validateattributes(startTime, {'double'}, {'scalar', 'real', 'positive', 'finite'})
            obj.StartTime = startTime;
            obj.prTime = startTime + events.seconds;
        end

        function [lastPress, lastRelease] = Poll(obj, role, pollTime)
        % Only transitions on the active keyboard are visible to this poll.

            lastPress = zeros(1, 256);
            lastRelease = zeros(1, 256);
            k = obj.prNext;
            while k <= numel(obj.prTime) && obj.prTime(k) <= pollTime
                if obj.prRole(k) == role
                    code = obj.prCode(k);
                    if obj.prDown(k)
                        lastPress(code) = obj.prTime(k);
                    else
                        lastRelease(code) = obj.prTime(k);
                    end
                end
                k = k + 1;
            end
            obj.prNext = k;
        end

        function Flush(obj, pollTime)
        % Discard pending transitions without releasing held keys.

            while obj.prNext <= numel(obj.prTime) && obj.prTime(obj.prNext) <= pollTime
                obj.prNext = obj.prNext + 1;
            end
        end

        function down = Held(obj, role, code, pollTime)
        % A state query must neither require nor consume a queue poll.

            matches = obj.prRole == role & obj.prCode == code;
            down = false(size(pollTime));
            for k = 1:numel(pollTime)
                latest = find(matches & obj.prTime <= pollTime(k), 1, 'last');
                if ~isempty(latest)
                    down(k) = obj.prDown(latest);
                end
            end
        end
    end
end
