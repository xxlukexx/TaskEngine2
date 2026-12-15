function buildTaskEngine(folder)
% Build the native Apple silicon presentation and timing modules together.
% Use a new directory so a running experiment keeps its original binaries.
    assert(strcmp(computer,'MACA64'), 'Use native Apple silicon MATLAB.')
    folder = char(folder);
    assert(startsWith(folder,'/') && ~isfolder(folder), 'Supply a new absolute build folder.')
    root = fileparts(mfilename('fullpath'));
    mkdir(folder)
    files = {'buildMetal.sh','teMetal.cpp','teMetalHost.mm','MetalSession.h', ...
        'RefreshSamples.h','teMetalSerial.h'};
    for k = 1:numel(files)
        copyfile(fullfile(root,'native','metal',files{k}), folder)
    end
    assert(~contains(folder, '''') && ~contains(matlabroot, ''''))
    [status, output] = system(sprintf('MATLAB_ROOT=''%s'' sh ''%s''', ...
        matlabroot, fullfile(folder,'buildMetal.sh')));
    assert(status == 0, '%s', output)
    mex('-R2018a','-outdir',folder,fullfile(root,'teMacRefresh.c'), ...
        'LDFLAGS=$LDFLAGS -framework CoreVideo -framework CoreGraphics -framework CoreFoundation')
    for file = {['teMetal.' mexext], 'teMetalHost', ['teMacRefresh.' mexext]}
        assert(isfile(fullfile(folder,file{1})), 'Missing %s.', file{1})
    end
end
