# Predict Queens single-family sale prices using only earlier sales.
# Run from the website root or the post10 directory. Raw workbooks stay in blog10.
post <- if (file.exists("blog/posts/post10/code/analysis.R")) "blog/posts/post10" else "."
raw <- Sys.getenv("BLOG10_DATA_DIR", unset = file.path(post, "..", "..", "..", "..", "blog10", "data"))
needed <- c("readxl", "dplyr", "ggplot2", "ranger", "xgboost", "readr")
missing <- needed[!vapply(needed, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing)) stop("Install missing packages: ", paste(missing, collapse = ", "))
dir.create(file.path(post, "results", "tables"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(post, "results", "figures"), recursive = TRUE, showWarnings = FALSE)
set.seed(6410)

read_year <- function(year) {
  path <- file.path(raw, paste0(year, "_queens.xlsx"))
  if (!file.exists(path)) stop("Missing input: ", path, ". Set BLOG10_DATA_DIR to your workbook folder.")
  x <- suppressWarnings(readxl::read_excel(path, skip = 6, .name_repair = "minimal"))
  names(x) <- tolower(gsub("[^a-zA-Z0-9]+", "_", trimws(names(x))))
  x <- dplyr::transmute(x, sale_date = as.Date(sale_date), neighborhood = trimws(neighborhood),
    category = building_class_category, price = as.numeric(sale_price),
    gross_sqft = as.numeric(gross_square_feet), land_sqft = as.numeric(land_square_feet),
    year_built = as.numeric(year_built), block = as.character(block), lot = as.character(lot), file_year = year)
  x
}
all_sales <- dplyr::bind_rows(lapply(2023:2025, read_year))
one_family <- dplyr::filter(all_sales, grepl("^01 ONE FAMILY", category),
                            !is.na(sale_date), as.integer(format(sale_date, "%Y")) == file_year)
# Bounds define a deliberately limited prediction population, not verified market arms-length sales.
clean <- dplyr::filter(one_family, !is.na(neighborhood), neighborhood != "",
  is.finite(price), price >= 100000, price <= 5000000,
  is.finite(gross_sqft), gross_sqft >= 200, gross_sqft <= 10000,
  is.finite(land_sqft), land_sqft >= 200, land_sqft <= 20000,
  is.finite(year_built), year_built >= 1800, year_built <= file_year)
clean <- dplyr::distinct(clean)
clean$age <- clean$file_year - clean$year_built
clean$log_gross <- log(clean$gross_sqft)
clean$log_land <- log(clean$land_sqft)
clean$parcel <- paste(clean$block, clean$lot, sep = "-")
counts <- data.frame(year = 2023:2025,
  source_rows = sapply(2023:2025, function(y) sum(all_sales$file_year == y)),
  one_family_rows = sapply(2023:2025, function(y) sum(one_family$file_year == y)),
  eligible_rows = sapply(2023:2025, function(y) sum(clean$file_year == y)))
readr::write_csv(counts, file.path(post, "results/tables/sample_counts.csv"))

# The 2024 validation set selects hyperparameters; 2025 remains untouched until final scoring.
train <- dplyr::filter(clean, file_year == 2023)
validation <- dplyr::filter(clean, file_year == 2024)
test <- dplyr::filter(clean, file_year == 2025)
stopifnot(nrow(train) > 100, nrow(validation) > 100, nrow(test) > 100)
prepare <- function(reference, other) {
  # Only neighborhoods with at least 20 reference sales get their own level.
  freq <- table(reference$neighborhood)
  lev <- c(sort(names(freq[freq >= 20])), "Other")
  transform_one <- function(z) {
    area <- ifelse(z$neighborhood %in% lev[-length(lev)], z$neighborhood, "Other")
    data.frame(log_gross = z$log_gross, log_land = z$log_land, age = z$age,
               neighborhood = factor(area, levels = lev), price = z$price)
  }
  list(reference = transform_one(reference), other = transform_one(other))
}
rmse <- function(actual, predicted) sqrt(mean((actual - predicted)^2))
mae <- function(actual, predicted) mean(abs(actual - predicted))
xmatrix <- function(z) model.matrix(~ log_gross + log_land + age + neighborhood - 1, z)
fit_forest <- function(train, mtry, min_node) ranger::ranger(price ~ ., data = train,
  num.trees = 250, mtry = mtry, min.node.size = min_node, seed = 6410,
  num.threads = 2, respect.unordered.factors = "order")
fit_boost <- function(train, depth, child) xgboost::xgb.train(
  params = list(objective = "reg:squarederror", max_depth = depth, eta = 0.05,
                min_child_weight = child, nthread = 2, seed = 6410),
  data = xgboost::xgb.DMatrix(xmatrix(train), label = train$price), nrounds = 200, verbose = 0)
pred_forest <- function(fit, z) predict(fit, data = z)$predictions
pred_boost <- function(fit, z) as.numeric(predict(fit, xmatrix(z)))
val <- prepare(train, validation)
grid <- data.frame(model = c("Random forest", "Random forest", "XGBoost", "XGBoost"),
  a = c(2, 3, 2, 4), b = c(10, 30, 10, 30))
grid$validation_mae <- NA_real_
for (i in seq_len(nrow(grid))) {
  if (grid$model[i] == "Random forest") {
    fit <- fit_forest(val$reference, grid$a[i], grid$b[i]); predictions <- pred_forest(fit, val$other)
  } else {
    fit <- fit_boost(val$reference, grid$a[i], grid$b[i]); predictions <- pred_boost(fit, val$other)
  }
  grid$validation_mae[i] <- mae(val$other$price, predictions)
}
readr::write_csv(grid, file.path(post, "results/tables/validation.csv"))
best_rf <- grid[which.min(ifelse(grid$model == "Random forest", grid$validation_mae, Inf)), ]
best_xgb <- grid[which.min(ifelse(grid$model == "XGBoost", grid$validation_mae, Inf)), ]
dev <- dplyr::bind_rows(train, validation)
final <- prepare(dev, test)
rf <- fit_forest(final$reference, best_rf$a, best_rf$b)
xgb <- fit_boost(final$reference, best_xgb$a, best_xgb$b)
predictions <- data.frame(actual = test$price, baseline = median(dev$price),
  random_forest = pred_forest(rf, final$other), xgboost = pred_boost(xgb, final$other))
performance <- data.frame(model = c("Training median", "Random forest", "XGBoost"),
  mae = sapply(predictions[-1], function(p) mae(predictions$actual, p)),
  rmse = sapply(predictions[-1], function(p) rmse(predictions$actual, p)))
rownames(performance) <- NULL
readr::write_csv(performance, file.path(post, "results/tables/test_metrics.csv"))
summary <- data.frame(train_2023 = nrow(train), validation_2024 = nrow(validation),
  test_2025 = nrow(test), unique_test_parcels_seen_in_dev = sum(unique(test$parcel) %in% unique(dev$parcel)),
  unique_test_parcels = length(unique(test$parcel)))
readr::write_csv(summary, file.path(post, "results/tables/study_summary.csv"))

# Permute each input on 2024 validation data using the validation-selected random forest.
# It describes predictive reliance, not causal effects, and correlated inputs can share importance.
rf_val <- fit_forest(val$reference, best_rf$a, best_rf$b)
base_error <- mae(val$other$price, pred_forest(rf_val, val$other))
features <- c("log_gross", "log_land", "age", "neighborhood")
importance <- data.frame(feature = features, increase_mae = sapply(features, function(feature) {
  shuffled <- val$other; set.seed(6410); shuffled[[feature]] <- sample(shuffled[[feature]])
  mae(val$other$price, pred_forest(rf_val, shuffled)) - base_error
}))
readr::write_csv(importance, file.path(post, "results/tables/validation_importance.csv"))
labels <- c(log_gross = "Building size", log_land = "Lot size", age = "Building age", neighborhood = "Neighborhood")
p1 <- ggplot2::ggplot(performance, ggplot2::aes(x = reorder(model, -mae), y = mae / 1000, fill = model)) +
  ggplot2::geom_col(width = .62, show.legend = FALSE) +
  ggplot2::scale_fill_manual(values = c("#a1a1aa", "#d97706", "#2563a6")) +
  ggplot2::labs(x = NULL, y = "Mean absolute error ($ thousands)", caption = "2025 Queens one-family sales; lower is better") +
  ggplot2::theme_minimal(base_size = 12)
p2 <- ggplot2::ggplot(importance, ggplot2::aes(x = reorder(labels[feature], increase_mae), y = increase_mae / 1000)) +
  ggplot2::geom_col(fill = "#d97706", width = .65) + ggplot2::coord_flip() +
  ggplot2::labs(x = NULL, y = "Increase in validation MAE ($ thousands)",
    caption = "2024 validation data; one feature shuffled at a time") + ggplot2::theme_minimal(base_size = 12)
ggplot2::ggsave(file.path(post, "results/figures/test-errors.png"), p1, width = 7, height = 4, dpi = 160)
ggplot2::ggsave(file.path(post, "results/figures/feature-importance.png"), p2, width = 7, height = 4, dpi = 160)
writeLines(capture.output(sessionInfo()), file.path(post, "results/session-info.txt"))
print(counts); print(grid); print(performance); print(importance); print(summary)
