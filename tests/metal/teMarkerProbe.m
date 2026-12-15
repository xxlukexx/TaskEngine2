classdef teMarkerProbe < tePresenter
% Block MATLAB deliberately during playback to test independent serial output.
    properties
        Stall = false
        Resumed = NaN
    end

    methods
        function KeyUpdate(obj)
            if obj.Stall
                obj.Stall = false;
                WaitSecs(.16);
                obj.Resumed = GetSecs;
            end
            KeyUpdate@tePresenter(obj)
        end
    end
end
