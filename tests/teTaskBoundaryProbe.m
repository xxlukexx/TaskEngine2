classdef teTaskBoundaryProbe < tePresenter
% Record where the presenter would run a post-hoc calibration.
    properties
        RepeatOnce = false
    end

    methods
        function ETPosthocCalibration(obj)
            obj.AddLog('topic', 'test_calibration', 'source', 'boundary_probe')
        end
    end
end
