classdef teProfileReplay < teEyeTracker_replay
% Time the poll that selected the sample used for the next gaze decision.
% Keep the acquisition clock separate from the time of the last sample.
    properties (SetAccess = private)
        PollStart = nan
        PollEnd = nan
    end

    methods
        function obj = teProfileReplay(rate)
            obj@teEyeTracker_replay(rate)
        end

        function gaze = UpdateGaze(obj)
            poll = GetSecs;
            gaze = UpdateGaze@teEyeTracker_replay(obj,poll);
            obj.PollEnd = GetSecs;
            obj.PollStart = poll;
        end
    end
end
