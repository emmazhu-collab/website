# Blog 10: Predicting Home Prices in Queens

This post compares a training-median benchmark, random forest, and XGBoost for predicting Queens one-family sale prices. The article is [`blog/posts/post10/index.qmd`](blog/posts/post10/index.qmd); its analysis code and saved results are in the same folder. This README focuses on Blog 10. The other posts retain their own article and replication files.

## Files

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

## Data and sample

The data come from the NYC Department of Finance's [Queens detailed annual sales reports](https://www.nyc.gov/site/finance/property/property-annualized-sales-update.page). The analysis uses three complete years, 2023–2025. It keeps one-family sales recorded in the corresponding file year, with a nonmissing neighborhood, prices from $100,000 to $5 million, building area from 200 to 10,000 square feet, lot area from 200 to 20,000 square feet, and year built from 1800 through the sale year. Exact duplicate selected records are removed. These rules define the sample but do not confirm that every remaining sale was an ordinary market transaction.

The eligible counts are 4,373 sales in 2023, 4,479 in 2024, and 4,612 in 2025. Predictors are log building area, log lot area, building age, and neighborhood. Neighborhoods with fewer than 20 observations in the fitting data and neighborhoods not seen during fitting are grouped as `Other`. Addresses and parcel identifiers are not model inputs; block and lot are used only to check overlap across years.

## Models and evaluation

Candidate models are fitted on 2023 sales. Two settings per algorithm are compared on 2024 sales using mean absolute error (MAE). The selected settings are then refitted on 2023–2024 and evaluated on 2025, which is held out from tuning. The median benchmark uses the combined fitting sample. The script uses random seed 6410.

| Method | 2025 MAE | 2025 RMSE |
|---|---:|---:|
| Training median | $273,201 | $418,640 |
| Random forest | $178,957 | $260,463 |
| XGBoost | $181,761 | $266,444 |

Random forest reduces test MAE by 34.5% relative to the median and about 1.5% relative to XGBoost. Its remaining average absolute error is about $179,000. The selected forest's permutation importance ranks neighborhood first, then building size, lot size, and building age. Importance measures predictive reliance, not causal effects. The complete candidate settings, outputs, and limitations are documented in the standalone project README.

## Reproduce the analysis

Open `studentname-website.Rproj` in RStudio. Make sure the three annual workbooks (`2023_queens.xlsx`, `2024_queens.xlsx`, `2025_queens.xlsx`) are available in the neighboring `blog10/data/` folder. Install the required packages once if needed:

```r
install.packages(c("readxl", "dplyr", "ggplot2", "ranger", "xgboost", "readr"))
```

From the website project root, run:

```r
source("blog/posts/post10/code/analysis.R")
```

The script regenerates the CSV tables, figures, and session information under `blog/posts/post10/results/`. It does not render the website. To update the page after reviewing the outputs, open `blog/posts/post10/index.qmd` and render it in Quarto. The standalone `blog10/` project can also run the same analysis independently, using its own local `data/` folder.

## Limitations

The analysis is retrospective: the annual files and some property characteristics may be released or updated after a sale. Some parcels appear in more than one year, and the sample filters limit which homes the results describe. The data lack details such as renovations and interior condition. MAE and RMSE summarize errors across sales; they are not confidence intervals for a specific property's value. The estimates can support comparisons with recent sales and local knowledge, but should not be treated as appraisals.
