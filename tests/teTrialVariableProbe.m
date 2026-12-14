classdef teTrialVariableProbe < tePresenter
% Deliver a left response at the food preference probe, after fixation.
    properties
        Deadline = inf
    end

    methods
        function obj = teTrialVariableProbe
            obj@tePresenter('adult');
        end

        function KeyFlush(obj)
            KeyFlush@tePresenter(obj)
            stack = dbstack;
            if numel(stack) < 2 || ~strcmp(stack(2).name, 'foodpref_trial')
                return
            end
            seconds = [.20; .30];
            role = ["participant"; "participant"];
            key = ["f"; "f"];
            down = [true; false];
            obj.StartKeyboardReplay(table(seconds, role, key, down));
        end

        function KeyUpdate(obj)
            if GetSecs > obj.Deadline
                obj.Deadline = inf;
                error('teTrialVariableProbe:Timeout', 'Timed out waiting for the test response.')
            end
            KeyUpdate@tePresenter(obj)
        end
    end
end
