function result = teStartPresentation(pres, backend, folder, hz, displayID)
% Choose a backend after OpenWindow and run the study preflight. Call
% before starting the session, with no participant viewing the display.
    if nargin<5, displayID = []; end
    backend = validatestring(backend,{'ptb','metal'});
    assert(~pres.MetalActive && isempty(pres.PresentationClock))
    assert(isfolder(folder), 'Create the study output folder first.')
    file = fullfile(folder,'preflight.mat');
    review = fullfile(folder,'preflightReview.mat');
    assert(~isfile(file) && ~isfile(review),'Use a fresh preflight folder.')
    if strcmp(backend,'metal')
        assert(hz==100 && isequal(displayID,2), 'Check the external 100 Hz display first.')
        pres.PreviewFlipMode = 'immediate';
        pres.PreviewMaxFPS = 30;
        pres.StartMetal(fullfile(folder,'metal'))
    end
    result = teCheckPresentation(pres,hz,file,100,displayID);
    result.backend = backend;
    save(review,'result')
end
