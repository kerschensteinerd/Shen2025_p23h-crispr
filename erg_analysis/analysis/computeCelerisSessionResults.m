function session = computeCelerisSessionResults(session)
% computeCelerisSessionResults Compute Celeris ERG and OP summary tables.

arguments
    session (1, 1) struct
end

if ~isfield(session, "records") || isempty(session.records)
    session.results = struct( ...
        "rawTable", table(), ...
        "ergSummaryTable", table(), ...
        "opSummaryTable", table());
    return;
end

records = session.records;
nRecords = numel(records);

recordNumber = zeros(nRecords, 1);
stepNumber = zeros(nRecords, 1);
sessionIndex = zeros(nRecords, 1);
sessionLabel = strings(nRecords, 1);
eyeLabel = strings(nRecords, 1);
signalType = strings(nRecords, 1);
channelLabel = strings(nRecords, 1);
stimulusLabel = strings(nRecords, 1);
stimulusValue = nan(nRecords, 1);
stimulusUnits = strings(nRecords, 1);
sampleRate = nan(nRecords, 1);
samplesPerWave = nan(nRecords, 1);
numAveraged = nan(nRecords, 1);
isIncluded = false(nRecords, 1);
notes = strings(nRecords, 1);

for idx = 1:nRecords
    recordNumber(idx) = records(idx).recordNumber;
    stepNumber(idx) = records(idx).stepNumber;
    sessionIndex(idx) = records(idx).sessionIndex;
    sessionLabel(idx) = string(records(idx).sessionLabel);
    eyeLabel(idx) = string(records(idx).eye);
    signalType(idx) = string(records(idx).signalType);
    channelLabel(idx) = string(records(idx).channelLabel);
    stimulusLabel(idx) = string(records(idx).stimulusLabel);
    stimulusValue(idx) = records(idx).stimulusValue;
    stimulusUnits(idx) = string(records(idx).stimulusUnits);
    sampleRate(idx) = records(idx).sampleRate;
    samplesPerWave(idx) = records(idx).samplesPerWave;
    numAveraged(idx) = records(idx).numAveraged;
    isIncluded(idx) = logical(records(idx).isIncluded);
    notes(idx) = string(records(idx).notes);
end

rawTable = table( ...
    (1:nRecords)', recordNumber, stepNumber, sessionIndex, sessionLabel, eyeLabel, ...
    signalType, channelLabel, stimulusLabel, stimulusValue, stimulusUnits, ...
    sampleRate, samplesPerWave, numAveraged, isIncluded, notes, ...
    'VariableNames', { ...
    'RecordIndex', 'RecordNumber', 'StepNumber', 'SessionIndex', 'SessionLabel', 'Eye', ...
    'SignalType', 'ChannelLabel', 'StimulusLabel', 'StimulusValue', 'StimulusUnits', ...
    'SampleRate', 'SamplesPerWave', 'NumAveraged', 'IsIncluded', 'Notes'});

includedTable = rawTable(rawTable.IsIncluded, :);
ergSummaryTable = localBuildErgSummary(records, includedTable);
opSummaryTable = localBuildOpSummary(records, includedTable);

session.results = struct( ...
    "rawTable", rawTable, ...
    "ergSummaryTable", ergSummaryTable, ...
    "opSummaryTable", opSummaryTable);
end

function ergSummaryTable = localBuildErgSummary(records, includedTable)
ergSummaryTable = table();
if isempty(includedTable)
    return;
end

ergTable = includedTable(includedTable.SignalType == "ERG", :);
if isempty(ergTable)
    return;
end

nRows = height(ergTable);
ergSummaryTable = table('Size', [nRows, 17], ...
    'VariableTypes', {'double', 'double', 'double', 'string', 'string', 'string', 'string', 'double', 'string', 'double', 'double', 'double', 'double', 'double', 'double', 'double', 'double'}, ...
    'VariableNames', {'RecordNumber', 'StepNumber', 'SessionIndex', 'SessionLabel', 'Eye', 'ChannelLabel', 'StimulusLabel', 'StimulusValue', 'StimulusUnits', 'NumAveraged', 'Baseline', 'Min', 'Max', 'AWave', 'BWave', 'AWaveTms', 'BWaveTms'});

for rowIdx = 1:nRows
    record = records(ergTable.RecordIndex(rowIdx));
    [baselineUv, minUv, maxUv, aWaveUv, bWaveUv, minTms, maxTms] = ...
        localComputeErgMeasures(record.timeMs(:), record.waveformUv(:));

    ergSummaryTable.RecordNumber(rowIdx) = record.recordNumber;
    ergSummaryTable.StepNumber(rowIdx) = record.stepNumber;
    ergSummaryTable.SessionIndex(rowIdx) = record.sessionIndex;
    ergSummaryTable.SessionLabel(rowIdx) = string(record.sessionLabel);
    ergSummaryTable.Eye(rowIdx) = string(record.eye);
    ergSummaryTable.ChannelLabel(rowIdx) = string(record.channelLabel);
    ergSummaryTable.StimulusLabel(rowIdx) = string(record.stimulusLabel);
    ergSummaryTable.StimulusValue(rowIdx) = record.stimulusValue;
    ergSummaryTable.StimulusUnits(rowIdx) = string(record.stimulusUnits);
    ergSummaryTable.NumAveraged(rowIdx) = record.numAveraged;
    ergSummaryTable.Baseline(rowIdx) = baselineUv;
    ergSummaryTable.Min(rowIdx) = minUv;
    ergSummaryTable.Max(rowIdx) = maxUv;
    ergSummaryTable.AWave(rowIdx) = aWaveUv;
    ergSummaryTable.BWave(rowIdx) = bWaveUv;
    ergSummaryTable.AWaveTms(rowIdx) = minTms;
    ergSummaryTable.BWaveTms(rowIdx) = maxTms;
end

ergSummaryTable = sortrows(ergSummaryTable, {'StepNumber', 'Eye', 'ChannelLabel', 'RecordNumber'});
end

function opSummaryTable = localBuildOpSummary(records, includedTable)
opSummaryTable = table();
if isempty(includedTable)
    return;
end

opTable = includedTable(includedTable.SignalType == "OP", :);
if isempty(opTable)
    return;
end

nRows = height(opTable);
opSummaryTable = table('Size', [nRows, 18], ...
    'VariableTypes', {'double', 'double', 'double', 'string', 'string', 'string', 'string', 'double', 'string', 'double', ...
    'double', 'double', 'double', 'double', 'double', 'double', 'double', 'double'}, ...
    'VariableNames', {'RecordNumber', 'StepNumber', 'SessionIndex', 'SessionLabel', 'Eye', 'ChannelLabel', 'StimulusLabel', 'StimulusValue', 'StimulusUnits', 'NumAveraged', ...
    'OP1Uv', 'OP1Tms', 'OP2Uv', 'OP2Tms', 'OP3Uv', 'OP3Tms', 'OP4Uv', 'OP4Tms'});

opSumUv = nan(nRows, 1);

for rowIdx = 1:nRows
    record = records(opTable.RecordIndex(rowIdx));
    metrics = localComputeOpMeasures(record.timeMs(:), record.waveformUv(:), record.sampleRate);

    opSummaryTable.RecordNumber(rowIdx) = record.recordNumber;
    opSummaryTable.StepNumber(rowIdx) = record.stepNumber;
    opSummaryTable.SessionIndex(rowIdx) = record.sessionIndex;
    opSummaryTable.SessionLabel(rowIdx) = string(record.sessionLabel);
    opSummaryTable.Eye(rowIdx) = string(record.eye);
    opSummaryTable.ChannelLabel(rowIdx) = string(record.channelLabel);
    opSummaryTable.StimulusLabel(rowIdx) = string(record.stimulusLabel);
    opSummaryTable.StimulusValue(rowIdx) = record.stimulusValue;
    opSummaryTable.StimulusUnits(rowIdx) = string(record.stimulusUnits);
    opSummaryTable.NumAveraged(rowIdx) = record.numAveraged;
    opSummaryTable.OP1Uv(rowIdx) = metrics.Amplitudes(1);
    opSummaryTable.OP1Tms(rowIdx) = metrics.LatenciesMs(1);
    opSummaryTable.OP2Uv(rowIdx) = metrics.Amplitudes(2);
    opSummaryTable.OP2Tms(rowIdx) = metrics.LatenciesMs(2);
    opSummaryTable.OP3Uv(rowIdx) = metrics.Amplitudes(3);
    opSummaryTable.OP3Tms(rowIdx) = metrics.LatenciesMs(3);
    opSummaryTable.OP4Uv(rowIdx) = metrics.Amplitudes(4);
    opSummaryTable.OP4Tms(rowIdx) = metrics.LatenciesMs(4);
    opSumUv(rowIdx) = metrics.SumUv;
end

opSummaryTable.OPSumUv = opSumUv;
opSummaryTable = sortrows(opSummaryTable, {'StepNumber', 'Eye', 'ChannelLabel', 'RecordNumber'});
end

function [baselineUv, minUv, maxUv, aWaveUv, bWaveUv, minTms, maxTms] = localComputeErgMeasures(timeMs, waveformUv)
baselineMask = timeMs < 0;
if any(baselineMask)
    baselineUv = mean(waveformUv(baselineMask), 'omitnan');
else
    baselineUv = 0;
end

smoothWave = movmean(waveformUv, 3);
searchMask = timeMs >= 0 & timeMs <= 200;
searchTime = timeMs(searchMask);
searchWave = smoothWave(searchMask);

if isempty(searchTime)
    baselineUv = NaN;
    minUv = NaN;
    maxUv = NaN;
    aWaveUv = NaN;
    bWaveUv = NaN;
    minTms = NaN;
    maxTms = NaN;
    return;
end

[maxUv, maxIdx] = max(searchWave);
[minUv, minIdx] = min(searchWave(1:maxIdx));

aWaveUv = baselineUv - minUv;
bWaveUv = maxUv - minUv;
minTms = searchTime(minIdx);
maxTms = searchTime(maxIdx);
end

function metrics = localComputeOpMeasures(timeMs, waveformUv, sampleRate)
metrics = struct( ...
    "Amplitudes", nan(1, 4), ...
    "LatenciesMs", nan(1, 4), ...
    "SumUv", NaN);

searchMask = timeMs >= 5 & timeMs <= 80;
searchTime = timeMs(searchMask);
searchWave = movmean(waveformUv(searchMask), 3);
if numel(searchWave) < 5
    return;
end

minSpacingSamples = max(1, ceil(sampleRate * 2 / 1000));
peakIndices = localFindLocalMaxima(searchWave);
troughIndices = localFindLocalMinima(searchWave);

selectedAmplitudes = nan(1, 4);
selectedLatencies = nan(1, 4);
selectedCount = 0;
lastAcceptedIndex = -inf;
searchStart = 1;

for peakIdx = peakIndices(:)'
    if peakIdx <= searchStart || (peakIdx - lastAcceptedIndex) < minSpacingSamples
        continue;
    end

    candidateTroughs = troughIndices(troughIndices < peakIdx & troughIndices >= searchStart);
    if isempty(candidateTroughs)
        continue;
    end

    troughIdx = candidateTroughs(end);
    amplitudeUv = searchWave(peakIdx) - searchWave(troughIdx);
    if amplitudeUv <= 0
        continue;
    end

    selectedCount = selectedCount + 1;
    selectedAmplitudes(selectedCount) = amplitudeUv;
    selectedLatencies(selectedCount) = searchTime(peakIdx);
    lastAcceptedIndex = peakIdx;
    searchStart = peakIdx + 1;

    if selectedCount >= 4
        break;
    end
end

metrics.Amplitudes = selectedAmplitudes;
metrics.LatenciesMs = selectedLatencies;
if any(~isnan(selectedAmplitudes))
    metrics.SumUv = sum(selectedAmplitudes, 'omitnan');
end
end

function indices = localFindLocalMaxima(values)
indices = [];
for idx = 2:(numel(values) - 1)
    if values(idx) > values(idx - 1) && values(idx) >= values(idx + 1)
        indices(end + 1) = idx; %#ok<AGROW>
    end
end
end

function indices = localFindLocalMinima(values)
indices = [];
for idx = 2:(numel(values) - 1)
    if values(idx) < values(idx - 1) && values(idx) <= values(idx + 1)
        indices(end + 1) = idx; %#ok<AGROW>
    end
end
end
