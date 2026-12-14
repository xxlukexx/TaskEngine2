classdef teResourceProbe < tePresenter
% Fail once after creating the real PTB windows and layers.

    properties
        FailOpen = true
    end

    methods
        function InitialiseLayers(obj)
            InitialiseLayers@tePresenter(obj)
            if obj.FailOpen
                obj.FailOpen = false;
                error('teResourceProbe:Open', 'Injected window setup failure.')
            end
        end
    end
end
