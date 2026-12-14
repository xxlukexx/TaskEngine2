function vars = teVariableTrial(varargin)
% Exercise nested calls, repeated markers and explicit multi-row returns.
    [pres, vars, task] = teReadyForTrial(varargin{:});
    assert(strcmp(vars.mixedinput, 'Keep My Case'))
    vars.shared = vars == pres.CurrentVariables;
    assert(~isfield(vars, 'outerValue'))

    switch vars.key
        case 'nested'
            vars.outerValue = 42;
            pres.SendEvent('REPEAT', 100);
            nestedTrial(pres, vars, task)
            pres.SendEvent('REPEAT', 101);
            pres.SendEvent({'PAYLOAD', 73}, 102);
            vars.seesnested = isfield(vars, 'nestedValue');

        case 'rows'
            % Only the first snapshot owns the marker. The two output rows
            % deliberately share a GUID. Do not spread events across rows.
            pres.SendEvent('FIRST_ROW', 103);
            first = struct(vars);
            first.answer = 'left';
            second = first;
            second.answer = 'right';
            fields = fieldnames(second);
            marker = fields(strcmpi(fields, 'ev_first_row'));
            if ~isempty(marker)
                second.(marker{1}) = nan;
            end
            vars = [first; second];
    end
end

function nestedTrial(varargin)
    [pres, vars] = teReadyForTrial(varargin{:});
    vars.nestedValue = 43;
    pres.SendEvent('NESTED', 100.5);
end
