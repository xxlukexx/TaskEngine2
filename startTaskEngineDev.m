function startTaskEngineDev(varargin)
% Load the same dependencies as the study setup, plus the test harness.
    startTaskEngine(varargin{:})
    addpath(fullfile(fileparts(mfilename('fullpath')),'tests'))
end
