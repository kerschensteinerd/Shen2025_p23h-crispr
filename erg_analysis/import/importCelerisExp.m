function [session, importInfo] = importCelerisExp(filePath, varargin)
% importCelerisExp Import a Celeris EXP file into the normalized session model.

if isstring(filePath)
    filePath = char(filePath);
end

if ~ischar(filePath) || isempty(filePath)
    error("ERG:InvalidImportPath", "Import path must be a character vector or string scalar.");
end

if ~isfile(filePath)
    error("ERG:FileNotFound", "File not found: %s", filePath);
end

logFcn = localResolveLogFcn(varargin{:});
overallTimer = tic;

readTimer = tic;
data = localReadBinaryFile(filePath);
readSeconds = toc(readTimer);
localLog(logFcn, sprintf('EXP file read: %.2f s.', readSeconds));

decodeTimer = tic;
[protocolTitle, subjectName, testDate] = localParseSessionMetadata(data, filePath);
[records, decodeInfo] = localDecodeRecords(data, protocolTitle, subjectName, filePath, logFcn);
decodeSeconds = toc(decodeTimer);
localLog(logFcn, sprintf('EXP block decode: %.2f s.', decodeSeconds));

if isempty(records)
    error("ERG:NoCelerisRecordsImported", ...
        "No ERG or OP records could be reconstructed from '%s'.", filePath);
end

session = struct();
session.sourceFile = filePath;
session.subject = subjectName;
session.testDate = testDate;
session.importedAt = datetime("now");
session.analysisSettings = struct( ...
    "baselineWindowMs", [-25, 0], ...
    "peakSearchWindowMs", [0, 200], ...
    "opSearchWindowMs", [5, 80], ...
    "opMinPeakSpacingMs", 2, ...
    "importProvider", "CELERIS_EXP", ...
    "protocolTitle", string(protocolTitle), ...
    "numSessions", 1, ...
    "numImportedRecords", numel(records), ...
    "numSkippedVepRecords", decodeInfo.SkippedVepCount);
session.records = records;
session.results = struct();

computeTimer = tic;
session = computeCelerisSessionResults(session);
computeSeconds = toc(computeTimer);
localLog(logFcn, sprintf('Computed Celeris session results in %.2f s.', computeSeconds));

importInfo = struct( ...
    "SourceType", "EXP", ...
    "ReadSeconds", readSeconds, ...
    "DecodeSeconds", decodeSeconds, ...
    "ComputeSeconds", computeSeconds, ...
    "SkippedVepRecords", decodeInfo.SkippedVepCount, ...
    "ImportedRecords", numel(records), ...
    "TotalSeconds", toc(overallTimer));
end

function data = localReadBinaryFile(filePath)
fid = fopen(filePath, 'r');
if fid == -1
    error("ERG:FileOpenFailed", "Could not open file: %s", filePath);
end

cleanupObj = onCleanup(@() fclose(fid));
data = fread(fid, [1, Inf], '*uint8');
end

function [records, decodeInfo] = localDecodeRecords(data, protocolTitle, subjectName, filePath, logFcn)
anchorPattern = uint8('CELERISRODENT:');
anchorPositions = strfind(data, anchorPattern);
if isempty(anchorPositions)
    error("ERG:CelerisAnchorNotFound", ...
        "Could not locate any Celeris record anchors in '%s'.", filePath);
end

stimulusLookup = localBuildStimulusLookup(data, anchorPositions, protocolTitle);

records = repmat(localEmptyRecord(), 1, numel(anchorPositions));
keepMask = false(1, numel(anchorPositions));
skippedVepCount = 0;
recordNumber = 1;

for anchorIdx = 1:numel(anchorPositions)
    blockStart = anchorPositions(anchorIdx);
    if anchorIdx < numel(anchorPositions)
        blockEnd = anchorPositions(anchorIdx + 1) - 1;
    else
        blockEnd = numel(data);
    end

    blockData = data(blockStart:blockEnd);
    blockInfo = localParseActualRecordBlock(blockData);
    if ~blockInfo.IsActualRecord
        continue;
    end

    signalType = string(blockInfo.SignalType);
    if signalType == "VEP"
        skippedVepCount = skippedVepCount + 1;
        localLog(logFcn, sprintf('Skipping VEP channel %s.', blockInfo.ChannelLabel));
        continue;
    end

    stimulusInfo = localResolveStimulusInfo(stimulusLookup, blockInfo.AnchorText, protocolTitle);
    records(recordNumber) = localBuildRecord( ...
        blockInfo, stimulusInfo, protocolTitle, subjectName, recordNumber);
    keepMask(recordNumber) = true;
    recordNumber = recordNumber + 1;
end

records = records(keepMask);
records = localFinalizeRecords(records, subjectName);
decodeInfo = struct("SkippedVepCount", skippedVepCount);
end

function stimulusLookup = localBuildStimulusLookup(data, anchorPositions, protocolTitle)
stimulusLookup = containers.Map("KeyType", "char", "ValueType", "any");

for anchorIdx = 1:numel(anchorPositions)
    anchorStart = anchorPositions(anchorIdx);
    if anchorIdx < numel(anchorPositions)
        blockEnd = anchorPositions(anchorIdx + 1) - 1;
    else
        blockEnd = numel(data);
    end

    blockData = data(anchorStart:blockEnd);
    anchorText = localReadCString(blockData);
    if strlength(anchorText) == 0
        continue;
    end

    mapKey = char(anchorText);
    if isKey(stimulusLookup, mapKey)
        continue;
    end

    stimulusLookup(mapKey) = localInferStimulusInfo(data, blockData, anchorStart, anchorText, protocolTitle);
end
end

function info = localInferStimulusInfo(data, blockData, anchorStart, anchorText, protocolTitle)
anchorFields = strsplit(char(anchorText), ':');
stimulusValue = localSafeTokenAsDouble(anchorFields, 4);
backgroundValue = localSafeTokenAsDouble(anchorFields, 6);

prefixStart = max(1, anchorStart - 96);
if isempty(data) || anchorStart <= 1
    prefixRuns = {};
else
    prefixRuns = localExtractPrintableRuns(data(prefixStart:(anchorStart - 1)), 4);
end
blockRuns = localExtractPrintableRuns(blockData, 4);

stimulusLabel = "";
stimulusUnits = "";

for idx = numel(prefixRuns):-1:1
    candidate = string(strtrim(prefixRuns{idx}));
    if localLooksLikeStimulusLabel(candidate)
        stimulusLabel = candidate;
        break;
    end
end

if strlength(stimulusLabel) == 0
    for idx = 1:numel(blockRuns)
        candidate = string(strtrim(blockRuns{idx}));
        if localLooksLikeStimulusLabel(candidate)
            stimulusLabel = candidate;
            break;
        end
    end
end

for idx = 1:numel(blockRuns)
    candidate = string(strtrim(blockRuns{idx}));
    if contains(lower(candidate), "cd.s/m")
        stimulusUnits = "cd.s/m^2";
        break;
    end
    if contains(lower(candidate), "cdm2") || contains(lower(candidate), "cd/m2")
        stimulusUnits = "cd/m^2";
        break;
    end
end

if strlength(stimulusLabel) == 0
    if backgroundValue > 0
        stimulusLabel = string(sprintf('LA Single %.3g Flash', stimulusValue));
    elseif contains(protocolTitle, "VEP")
        stimulusLabel = "Flash ERG/VEP";
    else
        stimulusLabel = string(sprintf('DA %.3g cd.s/m^2', stimulusValue));
    end
end

if strlength(stimulusUnits) == 0
    lowerLabel = lower(stimulusLabel);
    if contains(lowerLabel, "cd.s/m")
        stimulusUnits = "cd.s/m^2";
    elseif contains(lowerLabel, "cdm2") || contains(lowerLabel, "cd/m2")
        stimulusUnits = "cd/m^2";
    elseif contains(protocolTitle, "VEP")
        stimulusUnits = "cd/m^2";
    elseif backgroundValue >= 0
        stimulusUnits = "cd.s/m^2";
    end
end

info = struct( ...
    "AnchorText", string(anchorText), ...
    "StimulusLabel", string(strtrim(stimulusLabel)), ...
    "StimulusValue", stimulusValue, ...
    "StimulusUnits", string(stimulusUnits), ...
    "BackgroundValue", backgroundValue);
end

function tf = localLooksLikeStimulusLabel(candidate)
candidate = string(strtrim(candidate));
if strlength(candidate) == 0
    tf = false;
    return;
end

if contains(candidate, "CELERISRODENT") || contains(candidate, "ACQUISITION") || ...
        contains(candidate, "AMPLIFIER") || contains(candidate, "Baseline") || ...
        startsWith(candidate, "OD ") || startsWith(candidate, "OS ") || ...
        contains(candidate, "SYSDBA")
    tf = false;
    return;
end

tf = startsWith(candidate, "DA ") || startsWith(candidate, "LA ") || ...
    startsWith(candidate, "Flash ") || contains(lower(candidate), "cd.s/m") || ...
    contains(lower(candidate), "cdm2") || contains(lower(candidate), "flash");
end

function stimulusInfo = localResolveStimulusInfo(stimulusLookup, anchorText, protocolTitle)
mapKey = char(string(anchorText));
if isKey(stimulusLookup, mapKey)
    stimulusInfo = stimulusLookup(mapKey);
    return;
end

stimulusInfo = localInferStimulusInfo(uint8([]), uint8([]), 1, anchorText, protocolTitle);
end

function blockInfo = localParseActualRecordBlock(blockData)
blockInfo = struct( ...
    "IsActualRecord", false, ...
    "AnchorText", "", ...
    "AcquisitionText", "", ...
    "ChannelLabel", "", ...
    "AmplifierText", "", ...
    "SignalType", "", ...
    "Eye", "", ...
    "SampleRate", NaN, ...
    "PrestimMs", NaN, ...
    "PoststimMs", NaN, ...
    "NumAveraged", NaN, ...
    "WaveformUv", [], ...
    "WaveformBlocksUv", []);

    anchorText = localReadCString(blockData);
    if strlength(anchorText) == 0
        return;
    end

    espBlocks = localParseEspBlocks(blockData);
    hasAverage = any([espBlocks.Type] == 3);
    hasChannel = any([espBlocks.Type] == 2);
    if ~hasAverage || ~hasChannel
        return;
    end

    channelInfo = localParseChannelInfo(espBlocks);
    if strlength(channelInfo.ChannelLabel) == 0
        return;
    end

    acquisitionText = localExtractAsciiValue(blockData, 'ACQUISITION:');
    acquisition = localParseAcquisition(acquisitionText);
    sampleCount = localComputeSampleCount(acquisition.SampleRate, acquisition.PrestimMs, acquisition.PoststimMs);

    avgPayload = espBlocks(find([espBlocks.Type] == 3, 1, 'last')).Payload;
    try
        waveformUv = localDecodeWaveform(avgPayload, sampleCount);
    catch err
        error("ERG:CelerisWaveformDecodeFailed", ...
            "Could not decode average waveform for anchor '%s' channel '%s' (samples=%d, payload=%d): %s", ...
            char(anchorText), char(channelInfo.ChannelLabel), sampleCount, numel(avgPayload), err.message);
    end

    sweepBlocks = espBlocks([espBlocks.Type] == 5);
    waveformBlocksUv = [];
    if ~isempty(sweepBlocks)
        waveformBlocksUv = nan(sampleCount, numel(sweepBlocks));
        for blockIdx = 1:numel(sweepBlocks)
            try
                waveformBlocksUv(:, blockIdx) = localDecodeWaveform(sweepBlocks(blockIdx).Payload, sampleCount);
            catch err
                error("ERG:CelerisWaveformDecodeFailed", ...
                    "Could not decode sweep %d for anchor '%s' channel '%s' (samples=%d, payload=%d): %s", ...
                    blockIdx, char(anchorText), char(channelInfo.ChannelLabel), sampleCount, ...
                    numel(sweepBlocks(blockIdx).Payload), err.message);
            end
        end
    end

    numAveraged = acquisition.NumAveraged;
    if isnan(numAveraged) || numAveraged <= 0
        numAveraged = size(waveformBlocksUv, 2);
    end
    if isempty(waveformBlocksUv) && ~isempty(waveformUv)
        numAveraged = max(numAveraged, 1);
    end

    blockInfo = struct( ...
        "IsActualRecord", true, ...
        "AnchorText", string(anchorText), ...
        "AcquisitionText", string(acquisitionText), ...
        "ChannelLabel", string(channelInfo.ChannelLabel), ...
        "AmplifierText", string(channelInfo.AmplifierText), ...
        "SignalType", string(localInferSignalType(channelInfo.ChannelLabel)), ...
        "Eye", string(localInferEye(channelInfo.ChannelLabel)), ...
        "SampleRate", acquisition.SampleRate, ...
        "PrestimMs", acquisition.PrestimMs, ...
        "PoststimMs", acquisition.PoststimMs, ...
        "NumAveraged", numAveraged, ...
        "WaveformUv", waveformUv, ...
        "WaveformBlocksUv", waveformBlocksUv);
end

function espBlocks = localParseEspBlocks(blockData)
espBlocks = struct('Type', {}, 'PayloadLength', {}, 'Payload', {});
scanStart = 1;
pattern = uint8('ESP');
maxBlocks = numel(strfind(blockData, pattern));
if maxBlocks == 0
    return;
end

espBlocks(1:maxBlocks) = struct('Type', 0, 'PayloadLength', 0, 'Payload', uint8([]));
blockCount = 0;

while scanStart <= numel(blockData)
    searchPositions = strfind(blockData(scanStart:end), pattern);
    if isempty(searchPositions)
        break;
    end

    pos = scanStart + searchPositions(1) - 1;
    if pos + 15 > numel(blockData)
        break;
    end

    typeByte = double(blockData(pos + 3));
    if typeByte < 1 || typeByte > 6
        scanStart = pos + 1;
        continue;
    end

    payloadLength = double(typecast(uint8(blockData(pos + 12:pos + 15)), 'uint32'));
    payloadStart = pos + 16;
    payloadEnd = payloadStart + payloadLength - 1;
    if payloadLength <= 0 || payloadStart > numel(blockData)
        scanStart = pos + 1;
        continue;
    end
    payloadEnd = min(payloadEnd, numel(blockData));

    blockCount = blockCount + 1;
    espBlocks(blockCount) = struct( ...
        'Type', typeByte, ...
        'PayloadLength', payloadLength, ...
        'Payload', blockData(payloadStart:payloadEnd));
    scanStart = payloadEnd + 1;
end

espBlocks = espBlocks(1:blockCount);
end

function channelInfo = localParseChannelInfo(espBlocks)
channelInfo = struct("ChannelLabel", "", "AmplifierText", "");
channelBlocks = espBlocks([espBlocks.Type] == 2);
if isempty(channelBlocks)
    return;
end

printableRuns = localExtractPrintableRuns(channelBlocks(1).Payload, 3);
for idx = 1:numel(printableRuns)
    candidate = string(strtrim(printableRuns{idx}));
    if strlength(candidate) == 0
        continue;
    end
    if startsWith(candidate, "AMPLIFIER:")
        channelInfo.AmplifierText = candidate;
        continue;
    end
    if startsWith(candidate, "OD ") || startsWith(candidate, "OS ")
        channelInfo.ChannelLabel = localNormalizeChannelLabel(candidate);
        break;
    end
end
end

function acquisition = localParseAcquisition(acquisitionText)
parts = strsplit(char(acquisitionText), ':');
acquisition = struct( ...
    "SampleRate", localSafeTokenAsDouble(parts, 3), ...
    "PoststimMs", localSafeTokenAsDouble(parts, 4), ...
    "PrestimMs", localSafeTokenAsDouble(parts, 5), ...
    "NumAveraged", localSafeTokenAsDouble(parts, 8));
end

function sampleCount = localComputeSampleCount(sampleRate, prestimMs, poststimMs)
sampleCount = round(sampleRate .* (prestimMs + poststimMs) ./ 1000);
if isnan(sampleCount) || sampleCount <= 0
    error("ERG:InvalidCelerisSampleCount", ...
        "Could not derive the waveform sample count from the Celeris acquisition metadata.");
end
end

function waveformUv = localDecodeWaveform(payload, sampleCount)
waveformUv = [];
candidateOffsets = [113, 109, 105, 101, 97, 93, 89, 85, 117, 121, 125, 129];

for offset = candidateOffsets
    if offset > (numel(payload) - (sampleCount * 4) + 1)
        continue;
    end

    sampleStart = offset;
    sampleEnd = offset + (sampleCount * 4) - 1;
    if sampleEnd > numel(payload)
        continue;
    end

    values = double(typecast(uint8(payload(sampleStart:sampleEnd)), 'single'));
    if numel(values) ~= sampleCount || any(~isfinite(values)) || any(abs(values) > 1e7)
        continue;
    end

    span = max(values) - min(values);
    if span < 10
        continue;
    end

    % The payload amplitudes appear to be stored in nV; normalize to uV.
    waveformUv = values(:) ./ 1000;
    return;
end

if isempty(waveformUv)
    error("ERG:CelerisWaveformDecodeFailed", ...
        "Could not decode a waveform payload from a Celeris ESP record.");
end
end

function record = localBuildRecord(blockInfo, stimulusInfo, protocolTitle, subjectName, recordNumber)
sampleCount = numel(blockInfo.WaveformUv);
dtMs = 1000 / blockInfo.SampleRate;
timeMs = ((0:(sampleCount - 1))' .* dtMs) - blockInfo.PrestimMs;

record = localEmptyRecord();
record.recordNumber = recordNumber;
record.stepNumber = NaN;
record.sessionIndex = 1;
record.sessionLabel = string(subjectName);
record.eye = string(blockInfo.Eye);
record.protocol = string(protocolTitle);
record.signalType = string(blockInfo.SignalType);
record.channelLabel = string(blockInfo.ChannelLabel);
record.stimulusLabel = string(stimulusInfo.StimulusLabel);
record.stimulusValue = stimulusInfo.StimulusValue;
record.stimulusUnits = string(stimulusInfo.StimulusUnits);
record.flashDb = NaN;
record.backgroundDb = stimulusInfo.BackgroundValue;
record.sampleRate = blockInfo.SampleRate;
record.samplesPerWave = sampleCount;
record.numAveraged = blockInfo.NumAveraged;
record.timeMs = timeMs;
record.waveformUv = blockInfo.WaveformUv(:);
record.waveformBlocksUv = blockInfo.WaveformBlocksUv;
record.isIncluded = true;
record.notes = "";
end

function records = localFinalizeRecords(records, subjectName)
if isempty(records)
    return;
end

stimulusOrder = strings(0, 1);
for idx = 1:numel(records)
    label = string(records(idx).stimulusLabel);
    if ~any(stimulusOrder == label)
        stimulusOrder(end + 1, 1) = label; %#ok<AGROW>
    end
end

for idx = 1:numel(records)
    records(idx).recordNumber = idx;
    records(idx).sessionIndex = 1;
    records(idx).sessionLabel = string(subjectName);
    records(idx).stepNumber = find(stimulusOrder == string(records(idx).stimulusLabel), 1, 'first');
end
end

function [protocolTitle, subjectName, testDate] = localParseSessionMetadata(data, filePath)
printableRuns = localExtractPrintableRuns(data, 12);
protocolTitle = "";
for idx = 1:numel(printableRuns)
    candidate = string(strtrim(printableRuns{idx}));
    if startsWith(candidate, "Rodent ")
        protocolTitle = candidate;
        break;
    end
end
if strlength(protocolTitle) == 0
    protocolTitle = "Celeris Session";
end

subjectName = localSubjectFromFileName(filePath);
testDate = localDateFromFileName(filePath);

if isnat(testDate)
    titleDate = regexp(char(protocolTitle), '\d{1,2} [A-Za-z]+ \d{4}', 'match', 'once');
    if ~isempty(titleDate)
        try
            testDate = datetime(titleDate, 'InputFormat', 'd MMMM yyyy');
        catch
            testDate = NaT;
        end
    end
end
end

function subjectName = localSubjectFromFileName(filePath)
[~, fileStem] = fileparts(filePath);
tokens = regexp(fileStem, '^(.*?)(?:_ERG(?:_VEP)?)?(?:_\d{1,2}_\d{1,2}_\d{2,4})$', 'tokens', 'once');
if ~isempty(tokens) && ~isempty(tokens{1})
    subjectName = string(tokens{1});
else
    subjectName = string(fileStem);
end
end

function testDate = localDateFromFileName(filePath)
[~, fileStem] = fileparts(filePath);
tokens = regexp(fileStem, '_(\d{1,2})_(\d{1,2})_(\d{2,4})$', 'tokens', 'once');
if isempty(tokens)
    testDate = NaT;
    return;
end

monthValue = str2double(tokens{1});
dayValue = str2double(tokens{2});
yearValue = str2double(tokens{3});
if yearValue < 100
    yearValue = 2000 + yearValue;
end

try
    testDate = datetime(yearValue, monthValue, dayValue);
catch
    testDate = NaT;
end
end

function value = localSafeTokenAsDouble(parts, index)
value = NaN;
if index > numel(parts)
    return;
end

value = str2double(parts{index});
end

function value = localReadCString(data)
if isempty(data)
    value = "";
    return;
end

terminator = find(data == 0, 1, 'first');
if isempty(terminator)
    terminator = numel(data) + 1;
end

slice = data(1:(terminator - 1));
slice = slice(slice >= 32 & slice <= 126);
value = string(char(slice));
end

function asciiValue = localExtractAsciiValue(data, pattern)
asciiValue = "";
matchStart = strfind(data, uint8(pattern));
if isempty(matchStart)
    return;
end

slice = data(matchStart(1):end);
terminator = find(slice == 0, 1, 'first');
if isempty(terminator)
    terminator = numel(slice) + 1;
end

asciiValue = string(char(slice(1:(terminator - 1))));
end

function eyeLabel = localInferEye(channelLabel)
channelLabel = string(channelLabel);
if startsWith(channelLabel, "OD ")
    eyeLabel = "R";
elseif startsWith(channelLabel, "OS ")
    eyeLabel = "L";
else
    eyeLabel = "";
end
end

function signalType = localInferSignalType(channelLabel)
channelLabel = lower(string(channelLabel));
if contains(channelLabel, "vep")
    signalType = "VEP";
elseif contains(channelLabel, "no op")
    signalType = "ERG";
elseif startsWith(channelLabel, "od op") || startsWith(channelLabel, "os op")
    signalType = "OP";
else
    signalType = "ERG";
end
end

function channelLabel = localNormalizeChannelLabel(channelLabel)
channelLabel = string(strtrim(channelLabel));
trimChars = ["(", ")", "'", "%", "&", "*"];
while strlength(channelLabel) > 0
    lastChar = extractAfter(channelLabel, strlength(channelLabel) - 1);
    if any(lastChar == trimChars)
        channelLabel = extractBefore(channelLabel, strlength(channelLabel));
    else
        break;
    end
end
channelLabel = strtrim(channelLabel);
end

function printableRuns = localExtractPrintableRuns(data, minLength)
printableRuns = {};
if isempty(data)
    return;
end

runCells = cell(numel(data), 1);
runCount = 0;
runStart = [];
for idx = 1:numel(data)
    isPrintable = data(idx) >= 32 && data(idx) <= 126;
    if isPrintable && isempty(runStart)
        runStart = idx;
    elseif ~isPrintable && ~isempty(runStart)
        if (idx - runStart) >= minLength
            runCount = runCount + 1;
            runCells{runCount, 1} = char(data(runStart:(idx - 1)));
        end
        runStart = [];
    end
end

if ~isempty(runStart) && (numel(data) - runStart + 1) >= minLength
    runCount = runCount + 1;
    runCells{runCount, 1} = char(data(runStart:end));
end

printableRuns = runCells(1:runCount, 1);
end

function record = localEmptyRecord()
record = struct( ...
    "recordNumber", NaN, ...
    "stepNumber", NaN, ...
    "sessionIndex", NaN, ...
    "sessionLabel", "", ...
    "eye", "", ...
    "protocol", "", ...
    "signalType", "", ...
    "channelLabel", "", ...
    "stimulusLabel", "", ...
    "stimulusValue", NaN, ...
    "stimulusUnits", "", ...
    "flashDb", NaN, ...
    "backgroundDb", NaN, ...
    "sampleRate", NaN, ...
    "samplesPerWave", NaN, ...
    "numAveraged", NaN, ...
    "timeMs", [], ...
    "waveformUv", [], ...
    "waveformBlocksUv", [], ...
    "isIncluded", true, ...
    "notes", "");
end

function logFcn = localResolveLogFcn(varargin)
logFcn = [];
if isempty(varargin)
    return;
end

candidate = varargin{1};
if isa(candidate, 'function_handle')
    logFcn = candidate;
end
end

function localLog(logFcn, message)
if isempty(logFcn)
    return;
end

logFcn(string(message));
end
