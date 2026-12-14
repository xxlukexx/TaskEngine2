function varargout = teReadyForTrial(varargin)
% Prepare a TE or legacy ECK trial without detaching shared results.

    if nargin < 1 || ~isa(varargin{1}, 'tePresenter')
        error('Call trial functions with a tePresenter instance.')
    end
    if nargin < 2
        error('Trial variables are required.')
    end
    pres = varargin{1};

    % ExecuteList has already prepared the trial fields. Keep this handle
    % across nested calls so that task results and event times stay together.
    vars = varargin{2};
    shared = isa(vars, 'hstruct') && isa(pres.CurrentVariables, 'hstruct') && ...
        vars == pres.CurrentVariables;
    if ~shared || ~isfield(vars, 'type')
        % Standalone calls can still supply mixed-case structs or handles.
        vars = structFieldsToLowercase(vars);
        if shared
            pres.CurrentVariables = vars;
        end
    end

    % get task
    if nargin > 2
        task = varargin{3};
    else
        task = [];
    end

    % determine trial type
    switch lower(vars.type)
        case 'eck'
            % make ECK vars
            if ~isempty(vars)
                ECKVars = struct2cell(vars)';
                ECKVarNames = fieldnames(vars)';
            end
            % build output args
            varargout = {pres, vars, ECKVars, ECKVarNames};
            
        case 'trial'
            % build output args
            varargout = {pres, vars, task};
            
        otherwise
            error('teReadyForTrial can only accept list items of type ''trial'' or ''ECK''.')
            
    end
    
    pres.KeyFlush;
end
