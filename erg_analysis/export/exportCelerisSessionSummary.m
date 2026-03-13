function exportCelerisSessionSummary(session, outFile, ergSummaryTable, opSummaryTable, rawTable)
% exportCelerisSessionSummary Export Celeris records and measures to Excel.

arguments
    session (1, 1) struct
    outFile (1, :) char
    ergSummaryTable table = table()
    opSummaryTable table = table()
    rawTable table = table()
end

if ~isfield(session, "results") || ~isfield(session.results, "rawTable")
    session = computeCelerisSessionResults(session);
end

if isempty(rawTable)
    rawTable = session.results.rawTable;
end
if isempty(ergSummaryTable)
    ergSummaryTable = session.results.ergSummaryTable;
end
if isempty(opSummaryTable)
    opSummaryTable = session.results.opSummaryTable;
end

if isempty(rawTable) && isempty(ergSummaryTable) && isempty(opSummaryTable)
    error("ERG:NoResults", "No Celeris results are available to export.");
end

writetable(rawTable, outFile, 'Sheet', 'Records');
writetable(ergSummaryTable, outFile, 'Sheet', 'ERG_Measures');
writetable(opSummaryTable, outFile, 'Sheet', 'OP_Measures');
end
