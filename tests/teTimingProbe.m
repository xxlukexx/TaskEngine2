classdef teTimingProbe < tePresenter
% Inject delays in real trials without adding stalls to the production API.
    properties
        ScheduleFlicker = false
        StallFrame = inf
        StallSecs = .035
        Deadline = inf
        TrialCalls = 0
        PreviousTrial = ''
    end

    methods
        function obj = teTimingProbe
            obj@tePresenter('adult');
        end

        function [wall, local] = RefreshDisplay(obj, varargin)
        % The shared vis_ss trial clears the background before stimulation.
        % Use that flip as the anchor. The fixture uses non-fixation trials.
            if GetSecs > obj.Deadline
                obj.Deadline = inf;
                error('teTimingProbe:Timeout','Synthetic input did not finish the task.')
            end
            flicker = obj.ScheduleFlicker && obj.Animating;
            if flicker
                if ~isequal(obj.PreviousTrial, obj.CurrentTrialGUID)
                    obj.PreviousTrial = obj.CurrentTrialGUID;
                    obj.TrialCalls = 0;
                end
                obj.TrialCalls = obj.TrialCalls + 1;
                if obj.TrialCalls == obj.StallFrame
                    WaitSecs(obj.StallSecs);
                end
            end
            [wall,local] = RefreshDisplay@tePresenter(obj, varargin{:});
            if flicker && obj.ScheduleFlicker && obj.TrialCalls == 1
                obj.PresentationClock.BeginSequence(local)
            end
        end
    end
end
