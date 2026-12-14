function teConfigureGEN2020EEG(pres)
% Enable idle EEG alignment markers for GEN2020 before StartSession.
% Set up the EEG relay separately so its port stays in the site script.
    pres.EEGHeartbeatInterval = 8;
    pres.EEGHeartbeatCodes = 224:239;
    pres.EEGHeartbeatEnabled = true;
end
