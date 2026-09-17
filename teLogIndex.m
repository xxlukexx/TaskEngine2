classdef teLogIndex
%TELOGINDEX Cached numeric index over rows in a Task Engine log.
%
% The index owns one canonical log table and a sorted set of numeric index
% entries.  Each entry points back to a row in that table; extra entry-table
% variables are retained as query metadata.  teLogExtract and teLogFilter
% understand this type, so callers can opt into caching without changing the
% behaviour of their existing cell-array or table calls.

    properties (SetAccess = private)
        LogTable = table
        Entries = table
    end

    properties (Dependent, SetAccess = private)
        NumRows
        NumEntries
    end

    properties (Access = private)
        SortedValues = zeros(0, 1)
        SortedEntries = table
        SortedInputOrder = zeros(0, 1)
    end

    methods
        function obj = teLogIndex(logSource, entries)
        %TELOGINDEX Build a reusable index from a log and entry table.
        %
        % logSource may be a legacy cell-array log, a table, or teLog.  The
        % entry table must contain numeric LogRow and Value variables.  Other
        % variables are returned unchanged as metadata from QueryRange.

            if nargin == 0
                return
            end
            if nargin ~= 2
                error('teLogIndex:InvalidInput', ...
                    'Supply a log source and an index-entry table.')
            end

            obj.LogTable = localExtractTable(logSource);
            localValidateEntries(entries, height(obj.LogTable));
            obj.Entries = entries;

            if isempty(entries)
                return
            end
            inputOrder = (1:height(entries))';
            [obj.SortedValues, order] = sort(double(entries.Value(:)));
            obj.SortedEntries = entries(order, :);
            obj.SortedInputOrder = inputOrder(order);
        end

        function [rowMask, matches] = QueryRange(obj, lower, upper)
        %QUERYRANGE Find log rows with an indexed value in a closed interval.

            if ~isscalar(lower) || ~isscalar(upper) || ...
                    ~isfinite(lower) || ~isfinite(upper) || lower > upper
                error('teLogIndex:InvalidRange', ...
                    'Range bounds must be finite scalars with lower <= upper.')
            end

            rowMask = false(obj.NumRows, 1);
            matches = obj.Entries([], :);
            if obj.NumEntries == 0
                return
            end

            first = localLowerBound(obj.SortedValues, double(lower));
            afterLast = localUpperBound(obj.SortedValues, double(upper));
            if first >= afterLast
                return
            end

            selected = first:(afterLast - 1);
            matches = obj.SortedEntries(selected, :);
            inputOrder = obj.SortedInputOrder(selected);
            [~, restoreOrder] = sort(inputOrder);
            matches = matches(restoreOrder, :);
            rowMask(unique(double(matches.LogRow))) = true;
        end

        function value = get.NumRows(obj)
            value = height(obj.LogTable);
        end

        function value = get.NumEntries(obj)
            value = height(obj.Entries);
        end
    end
end

function tab = localExtractTable(source)
if isa(source, 'teLog')
    tab = source.LogTable;
elseif iscell(source)
    tab = teLogExtract(source);
elseif istable(source)
    tab = source;
else
    error('teLogIndex:InvalidLogSource', ...
        'Log source must be a cell array, table, or teLog object.')
end
end

function localValidateEntries(entries, numLogRows)
if ~istable(entries) || ...
        ~all(ismember({'LogRow', 'Value'}, entries.Properties.VariableNames))
    error('teLogIndex:InvalidEntries', ...
        'Index entries must be a table containing LogRow and Value.')
end
if ~isnumeric(entries.LogRow) || ~isnumeric(entries.Value) || ...
        ~isvector(entries.LogRow) || ~isvector(entries.Value) || ...
        numel(entries.LogRow) ~= height(entries) || ...
        numel(entries.Value) ~= height(entries)
    error('teLogIndex:InvalidEntries', ...
        'LogRow and Value must be numeric vectors with one value per entry.')
end
rows = double(entries.LogRow(:));
values = double(entries.Value(:));
if any(~isfinite(rows)) || any(rows < 1) || any(fix(rows) ~= rows) || ...
        any(rows > numLogRows) || any(~isfinite(values))
    error('teLogIndex:InvalidEntries', ...
        'Entries must reference valid log rows and contain finite values.')
end
end

function index = localLowerBound(values, target)
% First sorted position whose value is greater than or equal to target.
left = 1;
right = numel(values) + 1;
while left < right
    middle = floor((left + right) / 2);
    if middle <= numel(values) && values(middle) < target
        left = middle + 1;
    else
        right = middle;
    end
end
index = left;
end

function index = localUpperBound(values, target)
% First sorted position whose value is greater than target.
left = 1;
right = numel(values) + 1;
while left < right
    middle = floor((left + right) / 2);
    if middle <= numel(values) && values(middle) <= target
        left = middle + 1;
    else
        right = middle;
    end
end
index = left;
end
