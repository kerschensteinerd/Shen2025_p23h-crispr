function app = launchERGAnalyzer()
% launchERGAnalyzer  Entry point for the LKC ERG Analyzer (requires MATLAB).
%   Adds project source folders to the MATLAB path and launches the App
%   Designer GUI for importing and analyzing LKC .mdb ERG recordings.
%
%   Shen et al. (2025) — used to analyze scotopic/photopic ERG recordings
%   from P23H-CRISPR and control mice recorded on the LKC system.

launchTimer = tic;
setupErgAnalyzerPath();
launchContext = struct( ...
    "StartedAt", datetime("now"), ...
    "PathSetupSeconds", toc(launchTimer));
setappdata(0, 'ERGAnalyzerLaunchContext', launchContext);
app = ERGAnalyzerApp();
end
