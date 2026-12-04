# Blog 10: Predicting Queens home sale prices

The article compares a training-median benchmark, a random forest, and XGBoost on later Queens one-family sales. `index.qmd` presents the results. The analysis uses the NYC Department of Finance's public [annualized sales data](https://www.nyc.gov/site/finance/property/property-annualized-sales-update.page).

## Files and inputs

- `code/analysis.R`: reads the downloaded workbooks, cleans the data, tunes models, evaluates them and writes the tables and figures.
- `results/tables/sample_counts.csv`: source, one-family and eligible counts for each year.
- `results/tables/validation.csv`: candidate settings and 2024 MAE; `test_metrics.csv`: 2025 MAE and RMSE.
- `results/tables/validation_importance.csv`: random-forest permutation importance on the 2024 validation set; `study_summary.csv`: sample and repeat-parcel counts.
- `results/figures/`: the two figures in the article; `results/session-info.txt`: software versions.

Download the Queens **detailed annual sales reports** for 2023, 2024, and 2025 from the source page, and name them `2023_queens.xlsx`, `2024_queens.xlsx`, and `2025_queens.xlsx`. In the current local setup, these are in `../../../../blog10/data/` relative to the post folder, beside `website-recovered`. The rolling November 2025–October 2026 workbook is not used because it overlaps the 2025 annual file. Original workbooks are not changed or bundled in this website folder. Download the same files for replication; source revisions may change results.

## Reproduce the analysis

Open the website RStudio project and install missing packages once in the R Console:

```r
install.packages(c("readxl", "dplyr", "ggplot2", "ranger", "xgboost", "readr"))
```

From the website project root, run:

```r
source("blog/posts/post10/code/analysis.R")
```

For a different input location, set `BLOG10_DATA_DIR` to the directory containing the three workbooks before running the script, for example `Sys.setenv(BLOG10_DATA_DIR = "/path/to/data")`. The script also works from the `post10` folder with `source("code/analysis.R")`. It overwrites generated tables, figures and session information in this post's `results/`, but does not alter the input workbooks or render the article. Package versions and random-forest settings can affect exact reproduction; see `results/session-info.txt`.

## Design and limitations

The files are restricted to sales whose category begins `01 ONE FAMILY`, whose sale date falls in the file year, and whose neighborhood is present. Prices must be $100,000–$5 million, building area 200–10,000 square feet, lot area 200–20,000 square feet, and year built from 1800 through the sale year. These are explicit sample choices, not a guarantee of an arm's-length sale. Exact duplicate selected records are removed. No test-derived trimming or imputation is used.

The features are log building area, log lot area, age at sale (sale year minus year built), and neighborhood. Neighborhoods with fewer than 20 records in the applicable fitting set and unseen neighborhoods are grouped as `Other`; grouping is determined from the fitting data only. Street addresses, parcel identifiers, sale-price-derived fields and after-sale inputs are not predictors. The underlying records may nonetheless contain property characteristics revised after the transaction; point-in-time availability has not been independently established.

The 2023 file is used to fit candidates, 2024 to select settings by MAE, and 2025 only for final evaluation. Both selected models are refit on 2023–2024. The annual files are retrospective releases: the 2023 file is dated April 2024 and the 2024 file April 2025. Thus the split evaluates later sale years, but does not replicate information available at every sale date in real time. The baseline is the median sale price of the combined fitting sample. The validation grid compares random forest `mtry`/minimum node size of 2/10 and 3/30, and XGBoost depth/minimum child weight of 2/10 and 4/30. Forests use 250 trees; XGBoost uses 200 rounds and learning rate 0.05. The seed is 6410. The preferred random forest is chosen using validation results, not by tuning on test results.

Permutation importance is calculated on 2024 data using the forest fitted on 2023 and its validation-selected settings. It measures the increase in MAE after shuffling a feature once; it is not a causal effect and can be affected by correlations between predictors. The test includes some parcels also seen in earlier years, although block and lot are used only for the aggregate overlap count. Results are not necessarily representative of other home types, missing-data cases, price ranges, years, or new parcels, and errors should not be treated as appraisal uncertainty intervals.
