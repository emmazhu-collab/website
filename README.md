# Blog 10 and Blog 11: Analysis and Reproduction Guide

This website repository contains the articles and supporting analysis files for both posts:

- [Blog 10: Predicting Home Prices in Queens](blog/posts/post10/index.qmd)
- [Blog 11: How Do Monetary Policy Shocks Affect the U.S. Housing Market?](blog/posts/post11/index.qmd)

The instructions below run analysis code, not Quarto rendering or publication.

## Blog 10: Predicting Home Prices in Queens

This post compares a training-median benchmark, random forest, and XGBoost for predicting Queens one-family sale prices. The article is [`blog/posts/post10/index.qmd`](blog/posts/post10/index.qmd); its analysis code and saved results are in the same folder. The original workbooks are kept in the separate analysis project, as explained below.

### Files

```text
website-recovered/
├── README.md
├── studentname-website.Rproj
└── blog/posts/post10/
    ├── index.qmd
    ├── code/analysis.R
    └── results/
        ├── tables/
        │   ├── sample_counts.csv
        │   ├── validation.csv
        │   ├── test_metrics.csv
        │   ├── study_summary.csv
        │   └── validation_importance.csv
        ├── figures/
        │   ├── test-errors.png
        │   └── feature-importance.png
        └── session-info.txt
```

The analysis project with its own README and original workbooks is in the separate `blog10/` folder alongside this website project on the local computer. The article, figures, and aggregate results are included here; raw workbooks are not stored in this website repository.

### Data and sample

The data come from the NYC Department of Finance's [Queens detailed annual sales reports](https://www.nyc.gov/site/finance/property/property-annualized-sales-update.page). The analysis uses three complete years, 2023–2025. It keeps one-family sales recorded in the corresponding file year, with a nonmissing neighborhood, prices from $100,000 to $5 million, building area from 200 to 10,000 square feet, lot area from 200 to 20,000 square feet, and year built from 1800 through the sale year. Exact duplicate selected records are removed. These rules define the sample but do not confirm that every remaining sale was an ordinary market transaction.

The eligible counts are 4,373 sales in 2023, 4,479 in 2024, and 4,612 in 2025. Predictors are log building area, log lot area, building age, and neighborhood. Neighborhoods with fewer than 20 observations in the fitting data and neighborhoods not seen during fitting are grouped as `Other`. Addresses and parcel identifiers are not model inputs; block and lot are used only to check overlap across years.

### Models and evaluation

Candidate models are fitted on 2023 sales. Two settings per algorithm are compared on 2024 sales using mean absolute error (MAE). The selected settings are then refitted on 2023–2024 and evaluated on 2025, which is held out from tuning. The median benchmark uses the combined fitting sample. The script uses random seed 6410.

| Method | 2025 MAE | 2025 RMSE |
|---|---:|---:|
| Training median | $273,201 | $418,640 |
| Random forest | $178,957 | $260,463 |
| XGBoost | $181,761 | $266,444 |

Random forest reduces test MAE by 34.5% relative to the median and about 1.5% relative to XGBoost. Its remaining average absolute error is about $179,000. The selected forest's permutation importance ranks neighborhood first, then building size, lot size, and building age. Importance measures predictive reliance, not causal effects. The complete candidate settings, outputs, and limitations are documented in the standalone project README.

### Reproduce the analysis

Open `studentname-website.Rproj` in RStudio. Make sure the three annual workbooks (`2023_queens.xlsx`, `2024_queens.xlsx`, `2025_queens.xlsx`) are available in the neighboring `blog10/data/` folder. Install the required packages once if needed:

```r
install.packages(c("readxl", "dplyr", "ggplot2", "ranger", "xgboost", "readr"))
```

From the website project root, run:

```r
source("blog/posts/post10/code/analysis.R")
```

The script regenerates the CSV tables, figures, and session information under `blog/posts/post10/results/`. It does not render the website. To update the page after reviewing the outputs, open `blog/posts/post10/index.qmd` and render it in Quarto. The standalone `blog10/` project can also run the same analysis independently, using its own local `data/` folder.

### Limitations

The analysis is retrospective: the annual files and some property characteristics may be released or updated after a sale. Some parcels appear in more than one year, and the sample filters limit which homes the results describe. The data lack details such as renovations and interior condition. MAE and RMSE summarize errors across sales; they are not confidence intervals for a specific property's value. The estimates can support comparisons with recent sales and local knowledge, but should not be treated as appraisals.

## Blog 11: How Do Monetary Policy Shocks Affect the U.S. Housing Market?

The [article](blog/posts/post11/index.qmd) studies responses to a 0.25-percentage-point policy-rate shock using a four-variable Bayesian SVAR with two lags and an intercept. Python prepares the data, estimates the model, and draws impulse responses; R computes MCMC convergence diagnostics.

### Files and data

```text
blog/posts/post11/
├── index.qmd
├── code/
│   ├── analysis.py
│   └── diagnostics.R
├── data/
│   ├── CPIAUCSL.csv
│   ├── FEDFUNDS.csv
│   ├── MORTGAGE30US.csv
│   └── HOUST.csv
└── results/
    ├── monthly_transformed.csv
    ├── irf_summary.csv
    ├── diagnostic_chains.csv
    ├── diagnostics.csv
    ├── impulse-responses.png
    └── trace.png
```

| Model variable | Public FRED series | Transformation |
| --- | --- | --- |
| Inflation | [CPIAUCSL](https://fred.stlouisfed.org/series/CPIAUCSL) | Monthly CPI log change × 100 |
| Policy rate | [FEDFUNDS](https://fred.stlouisfed.org/series/FEDFUNDS) | Monthly level in percent |
| Mortgage rate | [MORTGAGE30US](https://fred.stlouisfed.org/series/MORTGAGE30US) | Average weekly rates within each calendar month |
| Housing starts | [HOUST](https://fred.stlouisfed.org/series/HOUST) | Log level × 100 |

The included snapshots are sufficient to run the website analysis without a new download or API key. The selected level sample is January 1990–September 2025: 429 months, reduced to 428 after calculating inflation and 426 after including two lags. No missing selected monthly levels are interpolated.

### Model and results

The recursive order is inflation, policy rate, mortgage rate, and housing starts. The model uses a matrix-normal/inverse-Wishart prior with Minnesota-style lag shrinkage. Four Gibbs chains each retain 2,000 draws after 1,000 warmup draws (seed 6411). Main intervals use all 8,000 retained draws and show the pointwise 16th–84th posterior percentiles.

| Response | Median | 68% credible interval |
| --- | ---: | ---: |
| Mortgage rate at month 6, percentage points | 0.0469 | [0.0340, 0.0592] |
| Housing starts at month 12, 100 log units (approximately percent) | 0.5470 | [0.0405, 1.0581] |
| Housing starts at month 24, 100 log units (approximately percent) | 0.3919 | [-0.1348, 0.9529] |

![Blog 11 impulse responses with 68% credible intervals](blog/posts/post11/results/impulse-responses.png)

![Blog 11 post-warmup policy-coefficient traces](blog/posts/post11/results/trace.png)

### Reproduce the website analysis

Use a terminal from the website project root. RStudio is optional; if using it, select the Terminal tab rather than the R Console. Install Python and R first, then install dependencies once:

```bash
python3 -m venv .venv
.venv/bin/python -m pip install numpy==2.1.3 pandas==2.3.3 scipy==1.15.3 matplotlib==3.10.0
Rscript -e 'install.packages("coda", repos="https://cloud.r-project.org")'
```

These commands use macOS/Linux virtual-environment paths. Run the analysis and diagnostics in order:

```bash
.venv/bin/python blog/posts/post11/code/analysis.py
Rscript blog/posts/post11/code/diagnostics.R
```

They regenerate the website's saved CSVs and two figures under `blog/posts/post11/results/`. They do not render or publish the page. The saved standalone run was verified with Python 3.13.9; package and R versions are recorded in that project's results.

The separate `blog11/` analysis project also contains a one-command runner (`code/run_all.py`), `requirements.txt`, data documentation, and the stable-draw sensitivity output. Those additional files are not part of this website folder. Its main results match the website analysis; its stable-only check retains 7,939 of 8,000 draws and gives a month-12 housing median of about 0.5449. Running the standalone project does not automatically update this website.

### Interpretation and limitations

The positive housing response is conditional on the model and recursive ordering; it does not show that raising rates causes more construction. Pointwise credible intervals are not simultaneous bands or frequentist confidence intervals. Four selected parameter and response quantities have classical R-hat near one, but the chains share initial values and these checks do not establish convergence for every parameter.

Omitted demand factors, changing policy regimes, near-zero rates, and source-method changes may affect interpretation. Freddie Mac changed its mortgage-rate method in November 2022, and housing-starts coverage changed in September 1992. The stable-draw check does not resolve identification problems. Use the saved data snapshots when reproducing this version because public series may be revised.
