# PLR Analysis (ISCAN)

MATLAB scripts for analyzing pupillary light responses (PLR) recorded with
the ISCAN pupillometry system. Used in Shen et al. (2025) to quantify
pupil constriction as a function of light intensity in P23H-CRISPR and
control mice.

## Pipeline Overview

The analysis proceeds in three sequential steps:

| Step | Script | Purpose |
|------|--------|---------|
| 1 | `ExcelfromTDA_parser_v3.m` | Parse ISCAN TDA exports (Excel) and normalize pupil traces to baseline |
| 2 | `PLR_analysis_individual.m` | Fit sigmoidal dose-response curve per animal; extract EC50 and Hill slope |
| 3 | `PLR_analysis_multiple.m` | Combine multiple animals, compute group means/SEM, compare conditions |

## Quick Start

```matlab
% Step 1: Parse raw ISCAN data
run('ExcelfromTDA_parser_v3.m')
% Select paired .xlsx (ISCAN export) and .mat (experimental parameters) files

% Step 2: Analyze individual sessions
run('PLR_analysis_individual.m')
% Select a *_parsed.mat file from Step 1

% Step 3: Compare groups
run('PLR_analysis_multiple.m')
% Select *_analyzed.mat files for each experimental condition
```

## Example Data

The `example/` folder contains a sample ISCAN export and its corresponding
parameter file for testing the pipeline:
- `ctl_20241026_M4.xlsx` — raw ISCAN TDA export
- `ctl_M4_20241026.mat` — experimental stimulus parameters

## Dependencies

- MATLAB (tested with R2023b+)
- Optimization Toolbox (`lsqcurvefit`)
- [uipickfiles](https://www.mathworks.com/matlabcentral/fileexchange/10867-uipickfiles) (File Exchange)
- [shadedErrorBar](https://www.mathworks.com/matlabcentral/fileexchange/26311-raacampbell-shadederrorbar) (File Exchange, Step 3 only)
