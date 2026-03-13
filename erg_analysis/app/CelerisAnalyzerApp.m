classdef CelerisAnalyzerApp < matlab.apps.AppBase
    % CelerisAnalyzerApp MATLAB desktop UI for Celeris EXP analysis.

    properties (Access = public)
        UIFigure matlab.ui.Figure
        GridLayout matlab.ui.container.GridLayout
        TabGroup matlab.ui.container.TabGroup

        ImportTab matlab.ui.container.Tab
        FilePathField matlab.ui.control.EditField
        SelectFileButton matlab.ui.control.Button
        ImportButton matlab.ui.control.Button
        SummaryTextArea matlab.ui.control.TextArea
        ImportLogArea matlab.ui.control.TextArea

        RawTab matlab.ui.container.Tab
        RawSessionDropDown matlab.ui.control.DropDown
        RawStimulusDropDown matlab.ui.control.DropDown
        RawEyeDropDown matlab.ui.control.DropDown
        RawSignalTypeDropDown matlab.ui.control.DropDown
        ShowExcludedCheckBox matlab.ui.control.CheckBox
        ExcludeSelectedButton matlab.ui.control.Button
        IncludeSelectedButton matlab.ui.control.Button
        RawAxes matlab.ui.control.UIAxes
        RawTable matlab.ui.control.Table

        ErgMeasuresTab matlab.ui.container.Tab
        ErgSessionDropDown matlab.ui.control.DropDown
        ErgStimulusDropDown matlab.ui.control.DropDown
        ErgEyeDropDown matlab.ui.control.DropDown
        ErgMeasuresTable matlab.ui.control.Table

        OpMeasuresTab matlab.ui.container.Tab
        OpSessionDropDown matlab.ui.control.DropDown
        OpStimulusDropDown matlab.ui.control.DropDown
        OpEyeDropDown matlab.ui.control.DropDown
        OpMeasuresTable matlab.ui.control.Table

        ExportTab matlab.ui.container.Tab
        ExportPathField matlab.ui.control.EditField
        BrowseExportButton matlab.ui.control.Button
        ExportButton matlab.ui.control.Button
        SaveMatButton matlab.ui.control.Button
    end

    properties (Access = private)
        Session struct = struct()
        FilteredRawRecordIndices double = []
        SelectedRawRows double = []
        LastInputDirectory string = string(pwd)
        LastOutputDirectory string = string(pwd)
    end

    methods (Access = private)
        function startupFcn(app)
            app.appendLog("Celeris Analyzer started.");
            launchContext = app.consumeLaunchContext();
            if isfield(launchContext, "PathSetupSeconds")
                app.appendLog(sprintf('Startup path setup: %.2f s.', launchContext.PathSetupSeconds));
            end

            app.SummaryTextArea.Value = { ...
                'No session loaded.'; ...
                'Expected workflow:'; ...
                '1. Import a Celeris EXP file or normalized MAT session.'; ...
                '2. Review ERG and OP traces, then exclude noisy records if needed.'; ...
                '3. Inspect ERG and OP measures and export workbook summaries.'};
            app.ExportPathField.Value = char(app.defaultExportPath());
            app.configureEmptyViews();
        end

        function launchContext = consumeLaunchContext(app) %#ok<MANU>
            launchContext = struct();
            if isappdata(0, 'CelerisAnalyzerLaunchContext')
                launchContext = getappdata(0, 'CelerisAnalyzerLaunchContext');
                rmappdata(0, 'CelerisAnalyzerLaunchContext');
            end
        end

        function tf = hasLoadedSession(app)
            tf = isfield(app.Session, "records") && ~isempty(app.Session.records);
        end

        function tf = sessionHasResults(app, session) %#ok<INUSD>
            tf = isfield(session, "results") && isstruct(session.results) && ...
                isfield(session.results, "rawTable") && ...
                isfield(session.results, "ergSummaryTable") && ...
                isfield(session.results, "opSummaryTable");
        end

        function configureEmptyViews(app)
            app.RawSessionDropDown.Items = {'All'};
            app.RawSessionDropDown.Value = "All";
            app.RawStimulusDropDown.Items = {'All'};
            app.RawStimulusDropDown.Value = "All";
            app.RawEyeDropDown.Items = {'All', 'R', 'L'};
            app.RawEyeDropDown.Value = "All";
            app.RawSignalTypeDropDown.Items = {'All', 'ERG', 'OP'};
            app.RawSignalTypeDropDown.Value = "All";
            app.RawTable.Data = table();
            app.clearAxes(app.RawAxes);
            title(app.RawAxes, "Raw Traces");
            xlabel(app.RawAxes, "Time (ms)");
            ylabel(app.RawAxes, "Amplitude (uV)");

            app.ErgSessionDropDown.Items = {'All'};
            app.ErgSessionDropDown.Value = "All";
            app.ErgStimulusDropDown.Items = {'All'};
            app.ErgStimulusDropDown.Value = "All";
            app.ErgEyeDropDown.Items = {'All', 'R', 'L'};
            app.ErgEyeDropDown.Value = "All";
            app.ErgMeasuresTable.Data = table();

            app.OpSessionDropDown.Items = {'All'};
            app.OpSessionDropDown.Value = "All";
            app.OpStimulusDropDown.Items = {'All'};
            app.OpStimulusDropDown.Value = "All";
            app.OpEyeDropDown.Items = {'All', 'R', 'L'};
            app.OpEyeDropDown.Value = "All";
            app.OpMeasuresTable.Data = table();
        end

        function updateForSession(app)
            rawTable = app.Session.results.rawTable;
            signalTypes = unique(string(rawTable.SignalType), 'stable');
            summaryLines = [ ...
                "Source: " + string(app.Session.sourceFile); ...
                "Subject: " + string(app.Session.subject); ...
                "Test date: " + string(app.Session.testDate); ...
                "Imported: " + string(app.Session.importedAt); ...
                "Records: " + string(numel(app.Session.records)); ...
                "Signals: " + join(signalTypes, ", ")];
            app.SummaryTextArea.Value = cellstr(summaryLines(:));

            app.configureRawControls(true);
            app.configureErgControls(true);
            app.configureOpControls(true);
            app.ExportPathField.Value = char(app.defaultExportPath());

            app.refreshRawView();
            app.refreshErgMeasuresView();
            app.refreshOpMeasuresView();
        end

        function configureRawControls(app, resetValues)
            rawTable = app.Session.results.rawTable;
            sessions = ["All"; unique(string(rawTable.SessionLabel), 'stable')];
            stimuli = ["All"; unique(string(rawTable.StimulusLabel), 'stable')];
            eyes = ["All"; unique(string(rawTable.Eye), 'stable')];
            signalTypes = ["All"; unique(string(rawTable.SignalType), 'stable')];

            app.RawSessionDropDown.Items = cellstr(sessions);
            app.RawStimulusDropDown.Items = cellstr(stimuli);
            app.RawEyeDropDown.Items = cellstr(eyes);
            app.RawSignalTypeDropDown.Items = cellstr(signalTypes);

            if resetValues || ~any(string(app.RawSessionDropDown.Items) == string(app.RawSessionDropDown.Value))
                app.RawSessionDropDown.Value = "All";
            end
            if resetValues || ~any(string(app.RawStimulusDropDown.Items) == string(app.RawStimulusDropDown.Value))
                app.RawStimulusDropDown.Value = "All";
            end
            if resetValues || ~any(string(app.RawEyeDropDown.Items) == string(app.RawEyeDropDown.Value))
                app.RawEyeDropDown.Value = "All";
            end
            if resetValues || ~any(string(app.RawSignalTypeDropDown.Items) == string(app.RawSignalTypeDropDown.Value))
                app.RawSignalTypeDropDown.Value = "All";
            end
        end

        function configureErgControls(app, resetValues)
            ergTable = app.Session.results.ergSummaryTable;
            sessions = "All";
            stimuli = "All";
            eyes = ["All", "R", "L"];
            if ~isempty(ergTable)
                sessions = ["All"; unique(string(ergTable.SessionLabel), 'stable')];
                stimuli = ["All"; unique(string(ergTable.StimulusLabel), 'stable')];
                eyes = ["All"; unique(string(ergTable.Eye), 'stable')];
            end

            app.ErgSessionDropDown.Items = cellstr(sessions);
            app.ErgStimulusDropDown.Items = cellstr(stimuli);
            app.ErgEyeDropDown.Items = cellstr(eyes);

            if resetValues || ~any(string(app.ErgSessionDropDown.Items) == string(app.ErgSessionDropDown.Value))
                app.ErgSessionDropDown.Value = "All";
            end
            if resetValues || ~any(string(app.ErgStimulusDropDown.Items) == string(app.ErgStimulusDropDown.Value))
                app.ErgStimulusDropDown.Value = "All";
            end
            if resetValues || ~any(string(app.ErgEyeDropDown.Items) == string(app.ErgEyeDropDown.Value))
                app.ErgEyeDropDown.Value = "All";
            end
        end

        function configureOpControls(app, resetValues)
            opTable = app.Session.results.opSummaryTable;
            sessions = "All";
            stimuli = "All";
            eyes = ["All", "R", "L"];
            if ~isempty(opTable)
                sessions = ["All"; unique(string(opTable.SessionLabel), 'stable')];
                stimuli = ["All"; unique(string(opTable.StimulusLabel), 'stable')];
                eyes = ["All"; unique(string(opTable.Eye), 'stable')];
            end

            app.OpSessionDropDown.Items = cellstr(sessions);
            app.OpStimulusDropDown.Items = cellstr(stimuli);
            app.OpEyeDropDown.Items = cellstr(eyes);

            if resetValues || ~any(string(app.OpSessionDropDown.Items) == string(app.OpSessionDropDown.Value))
                app.OpSessionDropDown.Value = "All";
            end
            if resetValues || ~any(string(app.OpStimulusDropDown.Items) == string(app.OpStimulusDropDown.Value))
                app.OpStimulusDropDown.Value = "All";
            end
            if resetValues || ~any(string(app.OpEyeDropDown.Items) == string(app.OpEyeDropDown.Value))
                app.OpEyeDropDown.Value = "All";
            end
        end

        function rawTable = getFilteredRawTable(app)
            rawTable = table();
            if ~app.hasLoadedSession()
                return;
            end

            rawTable = app.Session.results.rawTable;
            mask = true(height(rawTable), 1);

            sessionFilter = string(app.RawSessionDropDown.Value);
            stimulusFilter = string(app.RawStimulusDropDown.Value);
            eyeFilter = string(app.RawEyeDropDown.Value);
            signalFilter = string(app.RawSignalTypeDropDown.Value);

            if sessionFilter ~= "All"
                mask = mask & string(rawTable.SessionLabel) == sessionFilter;
            end
            if stimulusFilter ~= "All"
                mask = mask & string(rawTable.StimulusLabel) == stimulusFilter;
            end
            if eyeFilter ~= "All"
                mask = mask & string(rawTable.Eye) == eyeFilter;
            end
            if signalFilter ~= "All"
                mask = mask & string(rawTable.SignalType) == signalFilter;
            end
            if ~app.ShowExcludedCheckBox.Value
                mask = mask & rawTable.IsIncluded;
            end

            rawTable = rawTable(mask, :);
        end

        function measuresTable = getFilteredErgMeasuresTable(app)
            measuresTable = table();
            if ~app.hasLoadedSession()
                return;
            end

            measuresTable = app.Session.results.ergSummaryTable;
            if isempty(measuresTable)
                return;
            end

            sessionFilter = string(app.ErgSessionDropDown.Value);
            stimulusFilter = string(app.ErgStimulusDropDown.Value);
            eyeFilter = string(app.ErgEyeDropDown.Value);
            mask = true(height(measuresTable), 1);

            if sessionFilter ~= "All"
                mask = mask & string(measuresTable.SessionLabel) == sessionFilter;
            end
            if stimulusFilter ~= "All"
                mask = mask & string(measuresTable.StimulusLabel) == stimulusFilter;
            end
            if eyeFilter ~= "All"
                mask = mask & string(measuresTable.Eye) == eyeFilter;
            end

            measuresTable = measuresTable(mask, :);
        end

        function measuresTable = getFilteredOpMeasuresTable(app)
            measuresTable = table();
            if ~app.hasLoadedSession()
                return;
            end

            measuresTable = app.Session.results.opSummaryTable;
            if isempty(measuresTable)
                return;
            end

            sessionFilter = string(app.OpSessionDropDown.Value);
            stimulusFilter = string(app.OpStimulusDropDown.Value);
            eyeFilter = string(app.OpEyeDropDown.Value);
            mask = true(height(measuresTable), 1);

            if sessionFilter ~= "All"
                mask = mask & string(measuresTable.SessionLabel) == sessionFilter;
            end
            if stimulusFilter ~= "All"
                mask = mask & string(measuresTable.StimulusLabel) == stimulusFilter;
            end
            if eyeFilter ~= "All"
                mask = mask & string(measuresTable.Eye) == eyeFilter;
            end

            measuresTable = measuresTable(mask, :);
        end

        function refreshRawView(app, ~, ~)
            if ~app.hasLoadedSession()
                app.RawTable.Data = table();
                app.FilteredRawRecordIndices = [];
                app.SelectedRawRows = [];
                app.clearAxes(app.RawAxes);
                return;
            end

            filtered = app.getFilteredRawTable();
            app.FilteredRawRecordIndices = filtered.RecordIndex;
            app.SelectedRawRows = [];

            if isempty(filtered)
                app.RawTable.Data = table();
                app.clearAxes(app.RawAxes);
                title(app.RawAxes, "Raw Traces");
                xlabel(app.RawAxes, "Time (ms)");
                ylabel(app.RawAxes, "Amplitude (uV)");
                return;
            end

            hiddenColumns = ["RecordIndex", "SessionIndex"];
            app.RawTable.Data = filtered(:, setdiff(filtered.Properties.VariableNames, hiddenColumns, "stable"));

            app.clearAxes(app.RawAxes);
            hold(app.RawAxes, "on");
            for rowIdx = 1:height(filtered)
                record = app.Session.records(filtered.RecordIndex(rowIdx));
                [color, lineStyle] = app.traceStyleForRecord(filtered, rowIdx);

                if ~isempty(record.waveformBlocksUv)
                    sweepColor = min(color + 0.45, 1);
                    for blockIdx = 1:size(record.waveformBlocksUv, 2)
                        plot(app.RawAxes, record.timeMs(:), record.waveformBlocksUv(:, blockIdx), ...
                            "Color", sweepColor, "LineStyle", lineStyle, "LineWidth", 0.5);
                    end
                end

                plot(app.RawAxes, record.timeMs(:), record.waveformUv(:), ...
                    "Color", color, "LineStyle", lineStyle, "LineWidth", 1.3);
            end
            hold(app.RawAxes, "off");
            grid(app.RawAxes, "on");
            title(app.RawAxes, app.buildRawTitle(filtered));
            xlabel(app.RawAxes, "Time (ms)");
            ylabel(app.RawAxes, "Amplitude (uV)");
        end

        function [color, lineStyle] = traceStyleForRecord(app, filtered, rowIdx) %#ok<INUSD>
            if filtered.IsIncluded(rowIdx)
                lineStyle = "-";
                switch string(filtered.SignalType(rowIdx))
                    case "OP"
                        color = [0.85, 0.33, 0.10];
                    otherwise
                        color = [0.12, 0.47, 0.71];
                end
            else
                color = [0.6, 0.6, 0.6];
                lineStyle = "--";
            end
        end

        function titleText = buildRawTitle(app, filtered)
            signalFilter = string(app.RawSignalTypeDropDown.Value);
            eyeFilter = string(app.RawEyeDropDown.Value);
            stimulusFilter = string(app.RawStimulusDropDown.Value);

            if signalFilter == "All"
                signalPart = "all signal types";
            else
                signalPart = signalFilter;
            end
            if eyeFilter == "All"
                eyePart = "both eyes";
            elseif eyeFilter == "R"
                eyePart = "right eye";
            else
                eyePart = "left eye";
            end
            if stimulusFilter == "All"
                stimulusPart = "all stimuli";
            else
                stimulusPart = stimulusFilter;
            end

            titleText = sprintf('Raw Traces: %s, %s, %s (%d records)', ...
                char(signalPart), char(eyePart), char(stimulusPart), height(filtered));
        end

        function refreshErgMeasuresView(app, ~, ~)
            if ~app.hasLoadedSession()
                app.ErgMeasuresTable.Data = table();
                return;
            end

            measuresTable = app.getFilteredErgMeasuresTable();
            if any(strcmp(measuresTable.Properties.VariableNames, 'SessionIndex'))
                measuresTable = measuresTable(:, setdiff(measuresTable.Properties.VariableNames, "SessionIndex", "stable"));
            end
            app.ErgMeasuresTable.Data = measuresTable;
        end

        function refreshOpMeasuresView(app, ~, ~)
            if ~app.hasLoadedSession()
                app.OpMeasuresTable.Data = table();
                return;
            end

            measuresTable = app.getFilteredOpMeasuresTable();
            if any(strcmp(measuresTable.Properties.VariableNames, 'SessionIndex'))
                measuresTable = measuresTable(:, setdiff(measuresTable.Properties.VariableNames, "SessionIndex", "stable"));
            end
            app.OpMeasuresTable.Data = measuresTable;
        end

        function clearAxes(app, ax) %#ok<INUSD>
            if isempty(ax) || ~isvalid(ax)
                return;
            end
            hold(ax, "off");
            allChildren = findall(ax);
            allChildren(allChildren == ax) = [];
            if ~isempty(allChildren)
                delete(allChildren);
            end
            legend(ax, "off");
            cla(ax);
        end

        function startPath = resolveBrowseStartPath(app, currentValue, fallbackDirectory, defaultName) %#ok<INUSD>
            currentText = strtrim(char(string(currentValue)));
            if ~isempty(currentText)
                if isfolder(currentText)
                    startPath = currentText;
                    return;
                end
                currentFolder = fileparts(currentText);
                if ~isempty(currentFolder) && isfolder(currentFolder)
                    startPath = fullfile(currentFolder, defaultName);
                    return;
                end
            end

            fallbackText = strtrim(char(string(fallbackDirectory)));
            if ~isempty(fallbackText) && isfolder(fallbackText)
                startPath = fullfile(fallbackText, defaultName);
                return;
            end

            startPath = fullfile(pwd, defaultName);
        end

        function defaultPath = defaultExportPath(app)
            if app.hasLoadedSession()
                [~, sourceStem] = fileparts(char(string(app.Session.sourceFile)));
                defaultPath = fullfile(char(app.LastOutputDirectory), [sourceStem '_summary.xlsx']);
            else
                defaultPath = fullfile(char(app.LastOutputDirectory), 'celeris_summary.xlsx');
            end
        end

        function SelectFileButtonPushed(app, ~)
            startPath = app.resolveBrowseStartPath(app.FilePathField.Value, app.LastInputDirectory, '*.exp');
            [fileName, fileDir] = uigetfile({'*.exp;*.EXP;*.mat', 'Celeris session files (*.exp, *.EXP, *.mat)'}, ...
                "Select Celeris Session", startPath);
            if isequal(fileName, 0)
                return;
            end

            app.FilePathField.Value = fullfile(fileDir, fileName);
            app.LastInputDirectory = string(fileDir);
        end

        function ImportButtonPushed(app, ~)
            filePath = strtrim(app.FilePathField.Value);
            if strlength(filePath) == 0
                app.appendLog("No input file selected.");
                return;
            end

            try
                app.appendLog("Importing " + string(filePath));
                [~, ~, ext] = fileparts(char(filePath));
                ext = lower(string(ext));

                if ext == ".mat"
                    loadTimer = tic;
                    session = loadSessionMat(char(filePath));
                    importInfo = struct("TotalSeconds", toc(loadTimer));
                    if ~app.sessionHasResults(session)
                        session = computeCelerisSessionResults(session);
                    end
                elseif ext == ".exp"
                    [session, importInfo] = importCelerisExp(char(filePath), @(msg) app.appendLog(msg));
                else
                    error("ERG:UnsupportedCelerisFile", ...
                        "Unsupported file type '%s'. Expected .exp or .mat.", ext);
                end

                app.Session = session;
                app.updateForSession();
                app.appendLog(sprintf('Import completed in %.2f s.', importInfo.TotalSeconds));
            catch err
                app.appendLog("Import failed: " + string(err.message));
                uialert(app.UIFigure, err.message, "Import failed");
            end
        end

        function RawTableSelectionChanged(app, event)
            if isempty(event.Indices)
                app.SelectedRawRows = [];
                return;
            end

            app.SelectedRawRows = unique(event.Indices(:, 1), "stable");
        end

        function ExcludeSelectedButtonPushed(app, ~)
            app.setSelectedRecordsIncluded(false);
        end

        function IncludeSelectedButtonPushed(app, ~)
            app.setSelectedRecordsIncluded(true);
        end

        function setSelectedRecordsIncluded(app, includeValue)
            if isempty(app.SelectedRawRows) || isempty(app.FilteredRawRecordIndices)
                app.appendLog("No records selected.");
                return;
            end

            selectedIndices = app.FilteredRawRecordIndices(app.SelectedRawRows);
            for idx = 1:numel(selectedIndices)
                app.Session.records(selectedIndices(idx)).isIncluded = includeValue;
            end

            app.Session = computeCelerisSessionResults(app.Session);
            app.configureRawControls(false);
            app.configureErgControls(false);
            app.configureOpControls(false);
            app.refreshRawView();
            app.refreshErgMeasuresView();
            app.refreshOpMeasuresView();

            if includeValue
                app.appendLog("Selected records marked included.");
            else
                app.appendLog("Selected records excluded.");
            end
        end

        function BrowseExportButtonPushed(app, ~)
            startPath = app.resolveBrowseStartPath(app.ExportPathField.Value, app.LastOutputDirectory, 'celeris_summary.xlsx');
            [fileName, fileDir] = uiputfile("*.xlsx", "Export Celeris Summary", startPath);
            if isequal(fileName, 0)
                return;
            end

            app.ExportPathField.Value = fullfile(fileDir, fileName);
            app.LastOutputDirectory = string(fileDir);
        end

        function ExportButtonPushed(app, ~)
            if ~app.hasLoadedSession()
                app.appendLog("Nothing to export.");
                return;
            end

            outFile = strtrim(app.ExportPathField.Value);
            if strlength(outFile) == 0
                app.appendLog("No export path selected.");
                return;
            end

            try
                rawTable = app.getFilteredRawTable();
                ergSummaryTable = app.getFilteredErgMeasuresTable();
                opSummaryTable = app.getFilteredOpMeasuresTable();

                allowedRecordNumbers = [];
                if ~isempty(ergSummaryTable)
                    allowedRecordNumbers = [allowedRecordNumbers; ergSummaryTable.RecordNumber];
                end
                if ~isempty(opSummaryTable)
                    allowedRecordNumbers = [allowedRecordNumbers; opSummaryTable.RecordNumber];
                end
                if ~isempty(allowedRecordNumbers)
                    rawTable = rawTable(ismember(rawTable.RecordNumber, unique(allowedRecordNumbers)), :);
                end

                exportCelerisSessionSummary(app.Session, char(outFile), ergSummaryTable, opSummaryTable, rawTable);
                app.appendLog("Exported summary to " + string(outFile));
            catch err
                app.appendLog("Export failed: " + string(err.message));
                uialert(app.UIFigure, err.message, "Export failed");
            end
        end

        function SaveMatButtonPushed(app, ~)
            if ~app.hasLoadedSession()
                app.appendLog("Nothing to save.");
                return;
            end

            startPath = app.resolveBrowseStartPath("", app.LastOutputDirectory, 'celeris_session.mat');
            [fileName, fileDir] = uiputfile("*.mat", "Save Celeris Session", startPath);
            if isequal(fileName, 0)
                return;
            end

            outFile = fullfile(fileDir, fileName);
            app.LastOutputDirectory = string(fileDir);

            try
                saveSessionMat(app.Session, outFile);
                app.appendLog("Saved session to " + string(outFile));
            catch err
                app.appendLog("Save failed: " + string(err.message));
                uialert(app.UIFigure, err.message, "Save failed");
            end
        end

        function appendLog(app, message)
            if isempty(app.ImportLogArea.Value)
                app.ImportLogArea.Value = {char(message)};
                return;
            end

            current = cellstr(app.ImportLogArea.Value);
            current{end + 1, 1} = char(message);
            app.ImportLogArea.Value = current;
        end
    end

    methods (Access = private)
        function createComponents(app)
            app.UIFigure = uifigure("Visible", "off");
            app.UIFigure.Position = [100, 100, 1380, 860];
            app.UIFigure.Name = "Celeris Analyzer";

            app.GridLayout = uigridlayout(app.UIFigure, [1, 1]);
            app.GridLayout.RowHeight = {"1x"};
            app.GridLayout.ColumnWidth = {"1x"};

            app.TabGroup = uitabgroup(app.GridLayout);
            app.TabGroup.Layout.Row = 1;
            app.TabGroup.Layout.Column = 1;

            app.createImportTab();
            app.createRawTab();
            app.createErgMeasuresTab();
            app.createOpMeasuresTab();
            app.createExportTab();

            app.UIFigure.Visible = "on";
        end

        function createImportTab(app)
            app.ImportTab = uitab(app.TabGroup, "Title", "Import");
            grid = uigridlayout(app.ImportTab, [5, 3]);
            grid.RowHeight = {22, 32, "1x", "1x", "1x"};
            grid.ColumnWidth = {90, "1x", 120};
            grid.Padding = [12, 12, 12, 12];
            grid.RowSpacing = 8;
            grid.ColumnSpacing = 8;

            uilabel(grid, "Text", "Input File");
            app.FilePathField = uieditfield(grid, "text");
            app.FilePathField.Layout.Row = 1;
            app.FilePathField.Layout.Column = [2, 3];

            app.SelectFileButton = uibutton(grid, "push", "Text", "Browse...");
            app.SelectFileButton.Layout.Row = 2;
            app.SelectFileButton.Layout.Column = 2;
            app.SelectFileButton.ButtonPushedFcn = createCallbackFcn(app, @SelectFileButtonPushed, true);

            app.ImportButton = uibutton(grid, "push", "Text", "Import File");
            app.ImportButton.Layout.Row = 2;
            app.ImportButton.Layout.Column = 3;
            app.ImportButton.ButtonPushedFcn = createCallbackFcn(app, @ImportButtonPushed, true);

            summaryLabel = uilabel(grid, "Text", "Session Summary", "FontWeight", "bold");
            summaryLabel.Layout.Row = 3;
            summaryLabel.Layout.Column = [1, 2];
            app.SummaryTextArea = uitextarea(grid, "Editable", "off");
            app.SummaryTextArea.Layout.Row = [4, 5];
            app.SummaryTextArea.Layout.Column = [1, 2];

            logLabel = uilabel(grid, "Text", "Import Log", "FontWeight", "bold");
            logLabel.Layout.Row = 3;
            logLabel.Layout.Column = 3;
            app.ImportLogArea = uitextarea(grid, "Editable", "off");
            app.ImportLogArea.Layout.Row = [4, 5];
            app.ImportLogArea.Layout.Column = 3;
        end

        function createRawTab(app)
            app.RawTab = uitab(app.TabGroup, "Title", "Raw");
            grid = uigridlayout(app.RawTab, [3, 7]);
            grid.RowHeight = {28, "2x", "1.3x"};
            grid.ColumnWidth = {110, 180, 90, 110, 110, 120, "1x"};
            grid.Padding = [12, 12, 12, 12];
            grid.RowSpacing = 8;
            grid.ColumnSpacing = 8;

            app.RawSessionDropDown = uidropdown(grid, "Items", {'All'});
            app.RawSessionDropDown.Layout.Row = 1;
            app.RawSessionDropDown.Layout.Column = 1;
            app.RawSessionDropDown.ValueChangedFcn = createCallbackFcn(app, @refreshRawView, true);

            app.RawStimulusDropDown = uidropdown(grid, "Items", {'All'});
            app.RawStimulusDropDown.Layout.Row = 1;
            app.RawStimulusDropDown.Layout.Column = 2;
            app.RawStimulusDropDown.ValueChangedFcn = createCallbackFcn(app, @refreshRawView, true);

            app.RawEyeDropDown = uidropdown(grid, "Items", {'All', 'R', 'L'});
            app.RawEyeDropDown.Layout.Row = 1;
            app.RawEyeDropDown.Layout.Column = 3;
            app.RawEyeDropDown.ValueChangedFcn = createCallbackFcn(app, @refreshRawView, true);

            app.RawSignalTypeDropDown = uidropdown(grid, "Items", {'All', 'ERG', 'OP'});
            app.RawSignalTypeDropDown.Layout.Row = 1;
            app.RawSignalTypeDropDown.Layout.Column = 4;
            app.RawSignalTypeDropDown.ValueChangedFcn = createCallbackFcn(app, @refreshRawView, true);

            app.ShowExcludedCheckBox = uicheckbox(grid, "Text", "Show Excluded", "Value", false);
            app.ShowExcludedCheckBox.Layout.Row = 1;
            app.ShowExcludedCheckBox.Layout.Column = 5;
            app.ShowExcludedCheckBox.ValueChangedFcn = createCallbackFcn(app, @refreshRawView, true);

            app.ExcludeSelectedButton = uibutton(grid, "push", "Text", "Exclude");
            app.ExcludeSelectedButton.Layout.Row = 1;
            app.ExcludeSelectedButton.Layout.Column = 6;
            app.ExcludeSelectedButton.ButtonPushedFcn = createCallbackFcn(app, @ExcludeSelectedButtonPushed, true);

            app.IncludeSelectedButton = uibutton(grid, "push", "Text", "Include");
            app.IncludeSelectedButton.Layout.Row = 1;
            app.IncludeSelectedButton.Layout.Column = 7;
            app.IncludeSelectedButton.ButtonPushedFcn = createCallbackFcn(app, @IncludeSelectedButtonPushed, true);

            app.RawAxes = uiaxes(grid);
            app.RawAxes.Layout.Row = 2;
            app.RawAxes.Layout.Column = [1, 7];

            app.RawTable = uitable(grid);
            app.RawTable.Layout.Row = 3;
            app.RawTable.Layout.Column = [1, 7];
            app.RawTable.SelectionChangedFcn = createCallbackFcn(app, @RawTableSelectionChanged, true);
        end

        function createErgMeasuresTab(app)
            app.ErgMeasuresTab = uitab(app.TabGroup, "Title", "ERG Measures");
            grid = uigridlayout(app.ErgMeasuresTab, [2, 3]);
            grid.RowHeight = {28, "1x"};
            grid.ColumnWidth = {160, 220, "1x"};
            grid.Padding = [12, 12, 12, 12];
            grid.RowSpacing = 8;
            grid.ColumnSpacing = 8;

            app.ErgSessionDropDown = uidropdown(grid, "Items", {'All'});
            app.ErgSessionDropDown.Layout.Row = 1;
            app.ErgSessionDropDown.Layout.Column = 1;
            app.ErgSessionDropDown.ValueChangedFcn = createCallbackFcn(app, @refreshErgMeasuresView, true);

            app.ErgStimulusDropDown = uidropdown(grid, "Items", {'All'});
            app.ErgStimulusDropDown.Layout.Row = 1;
            app.ErgStimulusDropDown.Layout.Column = 2;
            app.ErgStimulusDropDown.ValueChangedFcn = createCallbackFcn(app, @refreshErgMeasuresView, true);

            app.ErgEyeDropDown = uidropdown(grid, "Items", {'All', 'R', 'L'});
            app.ErgEyeDropDown.Layout.Row = 1;
            app.ErgEyeDropDown.Layout.Column = 3;
            app.ErgEyeDropDown.ValueChangedFcn = createCallbackFcn(app, @refreshErgMeasuresView, true);

            app.ErgMeasuresTable = uitable(grid);
            app.ErgMeasuresTable.Layout.Row = 2;
            app.ErgMeasuresTable.Layout.Column = [1, 3];
        end

        function createOpMeasuresTab(app)
            app.OpMeasuresTab = uitab(app.TabGroup, "Title", "OP Measures");
            grid = uigridlayout(app.OpMeasuresTab, [2, 3]);
            grid.RowHeight = {28, "1x"};
            grid.ColumnWidth = {160, 220, "1x"};
            grid.Padding = [12, 12, 12, 12];
            grid.RowSpacing = 8;
            grid.ColumnSpacing = 8;

            app.OpSessionDropDown = uidropdown(grid, "Items", {'All'});
            app.OpSessionDropDown.Layout.Row = 1;
            app.OpSessionDropDown.Layout.Column = 1;
            app.OpSessionDropDown.ValueChangedFcn = createCallbackFcn(app, @refreshOpMeasuresView, true);

            app.OpStimulusDropDown = uidropdown(grid, "Items", {'All'});
            app.OpStimulusDropDown.Layout.Row = 1;
            app.OpStimulusDropDown.Layout.Column = 2;
            app.OpStimulusDropDown.ValueChangedFcn = createCallbackFcn(app, @refreshOpMeasuresView, true);

            app.OpEyeDropDown = uidropdown(grid, "Items", {'All', 'R', 'L'});
            app.OpEyeDropDown.Layout.Row = 1;
            app.OpEyeDropDown.Layout.Column = 3;
            app.OpEyeDropDown.ValueChangedFcn = createCallbackFcn(app, @refreshOpMeasuresView, true);

            app.OpMeasuresTable = uitable(grid);
            app.OpMeasuresTable.Layout.Row = 2;
            app.OpMeasuresTable.Layout.Column = [1, 3];
        end

        function createExportTab(app)
            app.ExportTab = uitab(app.TabGroup, "Title", "Export");
            grid = uigridlayout(app.ExportTab, [3, 4]);
            grid.RowHeight = {22, 32, "1x"};
            grid.ColumnWidth = {90, "1x", 120, 120};
            grid.Padding = [12, 12, 12, 12];
            grid.RowSpacing = 8;
            grid.ColumnSpacing = 8;

            uilabel(grid, "Text", "Output");

            app.ExportPathField = uieditfield(grid, "text");
            app.ExportPathField.Layout.Row = 1;
            app.ExportPathField.Layout.Column = [2, 4];

            app.BrowseExportButton = uibutton(grid, "push", "Text", "Browse...");
            app.BrowseExportButton.Layout.Row = 2;
            app.BrowseExportButton.Layout.Column = 2;
            app.BrowseExportButton.ButtonPushedFcn = createCallbackFcn(app, @BrowseExportButtonPushed, true);

            app.ExportButton = uibutton(grid, "push", "Text", "Export XLSX");
            app.ExportButton.Layout.Row = 2;
            app.ExportButton.Layout.Column = 3;
            app.ExportButton.ButtonPushedFcn = createCallbackFcn(app, @ExportButtonPushed, true);

            app.SaveMatButton = uibutton(grid, "push", "Text", "Save MAT");
            app.SaveMatButton.Layout.Row = 2;
            app.SaveMatButton.Layout.Column = 4;
            app.SaveMatButton.ButtonPushedFcn = createCallbackFcn(app, @SaveMatButtonPushed, true);
        end
    end

    methods (Access = public)
        function app = CelerisAnalyzerApp()
            createComponents(app)
            registerApp(app, app.UIFigure)
            runStartupFcn(app, @startupFcn)

            if nargout == 0
                clear app
            end
        end

        function delete(app)
            if isvalid(app.UIFigure)
                delete(app.UIFigure)
            end
        end
    end
end
