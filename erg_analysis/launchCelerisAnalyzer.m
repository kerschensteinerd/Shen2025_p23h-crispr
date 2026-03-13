function app = launchCelerisAnalyzer()
% launchCelerisAnalyzer Add project folders to the MATLAB path and start the Celeris app.

launchTimer = tic;
setupErgAnalyzerPath();
launchContext = struct( ...
    "StartedAt", datetime("now"), ...
    "PathSetupSeconds", toc(launchTimer));
setappdata(0, 'CelerisAnalyzerLaunchContext', launchContext);
app = CelerisAnalyzerApp();
end
