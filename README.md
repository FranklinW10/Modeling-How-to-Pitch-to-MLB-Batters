# Modeling How to Pitch to MLB Batters

Franklin Wohnoutka | Stat 172 Final Project | Drake University | 12/9/2026

## 1. Project Overview
- **Client:** A pitching staff preparing to face Luis Arraez
- **Goal:** Predict whether a pitch is neutral/good (1) or bad (0) for the batter, and understand which pitch and game variables most effect that outcome.
- **Target:** `DeltaPos = 1` if `delta_run_exp >= 0`, otherwise 0. Two-strike foul balls (which result in delta_run_exp = 0 ) count as positive because they extend the at-bat, tiring out the pitcher.
- **Methods:** Random forest (tuned `mtry`), logistic regression (MLE), lasso, ridge (with and without a zone x strikes interaction term), and a logistic regression for interpretation selected by lowest BIC.
- **Key findings:** We found that the zone the pitch is thrown in and the current number of strikes on the batter are primary what drive the outcome (DeltaPos). Pitching in the zone is optimal with 0 strikes and less optimal with 2 strikes.
Random forest was the best predictive model, achieving an AUC of .887, far better than randomly predicting (i.e. AUC=0.5)

## 2. Data Sources and Cleaning
- **Source:** Statcast pitch data pulled with the Python library `pybaseball` (`statcast_batter`) for Luis Arraez (MLBAM ID 650333), 2025-03-15 through 2026-10-01. The pull script is `00_pull_data.py`:

```python
from pybaseball import statcast_batter

arraez_id = 650333
data = statcast_batter(start_dt="2025-03-15", end_dt="2026-10-01", player_id=arraez_id)
data.to_csv("data/arraez_data.csv", index=False)
```

- **Raw file:** `data/arraez_data.csv` (5101 rows, 119 columns). It is included in the repo so the R analysis runs without Python. Re-pulling later may give slightly different data, because Statcast updates its records. After cleaning there are 5,080 pitches (4,064 train, 1,016 test).
- **All cleaning is done in code** (`01-Project2DataCleaning.R`).
- **Cleaning steps:**
  1. Built the binary target `DeltaPos` and dropped 14 rows where it was missing
  2. Kept 36 predictors the pitcher controls or that describe the game situation, plus the target (37 columns). Dropped deprecated, outcome, bat-tracking, redundant (multicollinear) and future-information columns (see `02-Project2CheckForRedundency.R`)
  3. Dropped `pitcher_days_since_prev_game` (340 missing values)
  4. Filled 2 missing `release_extension` and 142 missing `arm_angle` values with the column mean
  5. Dropped the rare pitch types EP, PO and FO
  6. Converted categorical variables to factors


## 3. Requirements
- R version [4.5.2]
- Packages: `tidyverse`, `tidymodels`, `randomForest`, `glmnet`, `pROC`, `caret`, `ggplot2`, `dplyr`, `forcats`

```r
install.packages(c("tidyverse", "tidymodels", "randomForest", "glmnet",
                   "pROC", "reshape2", "rpart", "rpart.plot", "pdp"))
```

## 4. How to Run
Set the working directory to the project folder, then run in order:

| Step | Script | What it does |
|---|---|---|
| 1 | `01-Project2DataCleaning.R` | Cleans the raw data and builds `Arraez` |
| 2 | `02-Project2CheckForRedundency.R` | Exploratory plots used to choose which columns to drop (optional, run on raw data) |
| 3 | `03-Project2RF` | 80/20 split (seed 2291352), tunes and fits the random forest as well as tests descriptive models and builds heat maps |
| 4 | `04_Project2_Lasso_Ridge` | Logistic (MLE), lasso, ridge, interaction versions |
| 5 | `05-Project2RF_Lasso_comp.R` | ROC curves and test metrics for all models |

- The other files are nested inside of `05-Project2RF_Lasso_comp.R`, so just running this file will run each other script and give the final ROC and AUC curves for each model
- The final 2 files, `ROCcurvewithpistatLassoRidge.R` create plots for the Ridge and lasso models with the optimal pi star labeled
- The random forest tuning is slow. Because of this the result is and creates a file called `rf_tuned.rds`. This file must be deleted to retune the forest
- Every random step uses `set.seed(2291352)`.

## 5. Repository Organization

The repository is organized into the following folders and files:

```text
Modeling-How-to-Pitch-to-MLB-Batters/
│
├── Data/
│   └── Contains the datasets used for the analysis.
│
├── Images/
│   └── Contains images and visualizations used in the project.
│
├── Presentation/
│   └── Contains the project presentation.
│
├── R Code/
│   └── Contains the R scripts used for data analysis, model fitting,
│       tuning, and evaluation.
│
└── README.md
    └── Project overview, methodology, results, and documentation.
```

## 6. Results Summary

All models were evaluated on the same 1,016-pitch test set. The random forest performed best overall, achieving an AUC of **0.887**, compared with approximately 0.85 for the logistic models with an interaction and 0.83 without one.

| Model | Test AUC | Sensitivity | Specificity |
|---|---:|---:|---:|
| Random Forest | **0.887** | 85% | 79% |
| Logistic (MLE) + Interaction | 0.853 | 89% | 71% |
| Lasso + Interaction | 0.855 | 90% | 70% |
| Ridge + Interaction | 0.849 | 90% | 70% |
| Logistic (MLE) | 0.833 | 90% | 68% |
| Lasso | 0.834 | 91% | 70% |
| Ridge | 0.833 | 88% | 71% |

The random forest was the strongest predictive model, correctly distinguishing positive and negative pitch outcomes better than the other models. Adding a zone x strikes interaction improved the AUC of all three logistic models, from approximately 0.83 to 0.85. However, lasso and ridge regularization made relatively little difference in predictive performance.

Variable importance from the random forest and coefficients from the lasso model both identified **pitch location (zone) and strike count** as the most important predictors. The interaction between these variables was also important. In particular, pitches in the strike zone were more likely to produce negative outcomes for Arraez when he had zero strikes. With two strikes, however, the batter's odds of a neutral or positive outcome increased substantially for pitches in the strike zone.

The final interpretable logistic regression model, selected using BIC, included zone, strikes, and their interaction. No additional predictors improved the model according to BIC. Pitch speed, spin, and movement did not provide enough additional explanatory value to justify including them.

**Overall, the results suggest that pitch location and the current strike count are the most useful factors for understanding outcomes against Luis Arraez.** The random forest is the best choice for prediction, while the simpler logistic regression model and its heatmap provide useful guidance for understanding how pitching strategy should change depending on the count.

## 7. Limitations
- One batter only (about 5,000 pitches)
- Random split by pitch, so pitches from the same at-bat can be in both train and test
- Cutoffs for sensitivity and specificity were chosen on the test set
- There are only 2 possible outcomes this means a home run, a very good outcome for the batter, and taking a ball, a minor good outcome for the batter are but into the same category. This is part of the reason pitches inside the zone were so good for the pitcher. 

## 8. Use of Generative AI
I used Generative AI for: Help with the creating the heatmap,  debugging errors, some LaTeX slide formatting, creating ROC curve graphs with optimal pi star labeled, creating predictor variable correlation plots, and the creation of this README. All analysis decisions and final code were reviewed and run by me.
