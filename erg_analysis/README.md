# ERG Analyzer

MATLAB application for importing and analyzing electroretinographic (ERG)
recordings from LKC and Celeris systems. Used in Shen et al. (2025) for
scotopic and photopic ERG analysis of P23H-CRISPR and control mice.

## Quick Start (requires MATLAB)

```matlab
cd('/path/to/erg_analysis')
setupErgAnalyzerPath
launchERGAnalyzer        % LKC .mdb files
launchCelerisAnalyzer    % Celeris .EXP files
```

## What the App Does

- Imports legacy LKC `.mdb` files and Celeris `.EXP` files
- Displays raw sweeps and averaged traces per session, protocol, eye, and flash level
- Computes ERG measures: a-wave amplitude/latency, b-wave amplitude/latency
- Computes oscillatory potential (OP) measures for Celeris recordings
- Supports sweep exclusion for artifact rejection
- Exports measures and traces to Excel (`.xlsx`) and MATLAB (`.mat`)

## Repository Layout

| Directory  | Contents |
|------------|----------|
| `app/`     | MATLAB App Designer GUI classes (`ERGAnalyzerApp`, `CelerisAnalyzerApp`) |
| `analysis/`| ERG measure computation and session result builders |
| `import/`  | Importers for `.mdb` (LKC) and `.EXP` (Celeris) file formats |
| `export/`  | Excel and `.mat` session export functions |

### Root-level utilities

| File | Purpose |
|------|---------|
| `launchERGAnalyzer.m` | Entry point: sets up paths and opens the LKC analyzer |
| `launchCelerisAnalyzer.m` | Entry point: sets up paths and opens the Celeris analyzer |
| `setupErgAnalyzerPath.m` | Adds source folders to the MATLAB path |
| `getErgAnalyzerRoot.m` | Resolves the project root directory |
| `getErgAnalyzerVersion.m` | Returns the current version string |
| `getErgAnalyzerCacheDir.m` | Returns the per-user cache directory for faster re-imports |

## Dependencies

- MATLAB (tested with R2023b+)
- For `.mdb` import on macOS/Linux: UCanAccess JDBC jars (see `IMPORTER_REQUIREMENTS.md`)
- For `.mdb` import on Windows: Microsoft Access Database Engine (ADO/OLEDB)
