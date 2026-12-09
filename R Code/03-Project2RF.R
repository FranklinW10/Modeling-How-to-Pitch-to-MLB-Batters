############################################
# PREPARING rf
############################################
source("Project2/Project2DataCleaning.R") 
library(pROC) # roc curves
library(ggplot2)
library(dplyr)
#Make sure to run data cleaning first 


RNGkind(sample.kind = "default")

set.seed(2291352)

#Creating train test split
train.idx <- sample(x=1:nrow(Arraez),size=0.8*nrow(Arraez))
train.idx


train.df <- Arraez[train.idx,]
test.df <- Arraez[-train.idx,]

dim(train.df)

dim(test.df)
#Turn delta pos into a factor
myforest <- randomForest(DeltaPos ~ . ,
                         data = train.df, #TRAINING DATA
                         ntree = 1000, #fit B=1000 classification trees
                         mtry = 6,
                         importance = TRUE ,#. can help us identify important preds
)

myforest
# OOB estimate of  error rate: 20.69%
# Accuracy    = (1660 + 1563) / 4064 = 0.7931
# Sensitivity = 1660 / (1660 + 294)  = 0.8495
# Specificity = 1563 / (1563 + 547)  = 0.7408
summary(train.df)
str(train.df)

####################################################################
# TUNING OUR FOREST 
####################################################################

rf_model <- rand_forest(mtry =tune(), #this tells it that we want to tune mtry
                        trees = 1000) %>% #fixB(as large as you can afford)
  set_mode("classification") %>% #because we are not doing regression
  set_engine("randomForest") # because there are multiple packages that do it 


rf_rec <- recipe(DeltaPos ~ ., data=train.df) 

rf_wf <- workflow() %>%
  add_model(rf_model) %>%
  add_recipe(rf_rec)



#(step 4) create folds for cross validation
set.seed(2291352) 
folds <- vfold_cv(train.df, v=5) # splits the Training DATA into 5 folds


if (file.exists("project2/rf_tuned.rds")) {
  rf_tuned <- readRDS("project2/rf_tuned.rds")
} else {
  rf_tuned <- tune_grid(
    rf_wf,
    resamples = folds,
    grid = tibble(mtry = c(1:12)),
    metrics = metric_set(roc_auc)
  )
  saveRDS(rf_tuned, "project2/rf_tuned.rds")
}

rf_results <- rf_tuned %>% collect_metrics()
view(rf_results)

best_params <- select_best(rf_tuned, metric = "roc_auc")
#mtry of 10

if (file.exists("project2/final_rest.rds")) {
  final_rest <- readRDS("project2/final_rest.rds")
} else {
  set.seed(2291352)
  final_rest <- randomForest(DeltaPos ~ ., data = train.df, ntree = 1000,
                             mtry = best_params %>% pull(mtry),
                             importance = TRUE)
  saveRDS(final_rest, "project2/final_rest.rds")
}

final_rest
# OOB estimate of  error rate: 20.52%
#Accuracy =  (1657 + 1573) / 4064 =  0.795 (79.5%)
#Sensitivity = 1657 / 1954 = 0.848 (84.8%)
#Specificity = 1573 / 2110 0.745 (74.5%)
# This is not much better

##################################
# RESULTS -----------------------
##################################

pi_hat <- predict(final_rest, test.df, type = "prob")[,"1"] #POSITIVE EVENT = 1

rocCurve <- roc(response = test.df$DeltaPos, #first give it the truth
                predictor = pi_hat, #give it a predicted probabilities of POSITIVE EVENT
                levels = c(0,1)) #c(negative level, positive level)
plot(rocCurve, print.thres = TRUE, print.auc=TRUE)
rocCurve
#If we set pi* = .536 we can achieve a specificity of .794,
#and a sensitivity of .850
#Area under the curve is 0.887

pi_star <- coords(rocCurve, "best", ret = "threshold")$threshold[1]
pi_star # <- 0.5355

test.preds.rf <- test.df %>%
  mutate(forest_pred = factor(ifelse(pi_hat > pi_star, 1, 0), levels = c(0, 1)))

conf_mat <- table(Actual = test.preds.rf$DeltaPos,
                  Predicted = test.preds.rf$forest_pred)

conf_mat
#Predicted
# Actual   0   1
# 0 435 113
# 1  70 398
#Accuracy = (398 + 435) / 1016 = 833 / 1016 = 0.820 (82.0%)
#Sensitivity = 398 / (398 + 70) = 398 / 468 = 0.850 (85.0%)
#Specificity = 435 / (435 + 113) = 435 / 548 = 0.794 (79.4%)

varImpPlot(final_rest, type = 1)

varImpPlot(final_rest, type = 2)

#################################
# TESTING WITH SPECIFIC VARIABLES
################################

#now fit a logistic regression in R
ms1 <- glm(DeltaPos ~ strikes,
          data = train.df,
          family = binomial(link = "logit"))
BIC(ms1)
#5356.678
mz1 <- glm(DeltaPos ~ zone,
           data = train.df, family = binomial(link = "logit"))
BIC(mz1)
#4467.591

m2 <- glm(DeltaPos ~ zone + strikes,
           data = train.df, family = binomial(link = "logit"))
BIC(m2)
#4260.347

m3 <- glm(DeltaPos ~ zone + strikes + plate_x + plate_z,
          data = train.df, family = binomial(link = "logit"))
BIC(m3)
#4271.755

m4 <- glm(DeltaPos ~ zone + strikes + balls,
          data = train.df, family = binomial(link = "logit"))

m5 <- glm(DeltaPos ~ zone + strikes + vz0,
          data = train.df, family = binomial(link = "logit"))

m6 <- glm(DeltaPos ~ zone + strikes + zone:strikes,   # does the count change what each zone means?
          data = train.df, family = binomial(link = "logit"))

BIC(m2, m4, m5, m6)
#   df      BIC
#m2 15 4260.347
#m4 18 4268.252
#m5 16 4268.527
#m6 39 4205.756
#model m6 is the best here

n <- nrow(train.df)

# Which single variable, added to m2, lowers the criterion most?
# k = log(n) makes add1() use BIC instead of AIC.
add1(m6,
     scope = ~ . + plate_x + plate_z + balls + inning + pitch_number +
       at_bat_number + release_pos_x + release_pos_z + release_pos_y +
       release_spin_rate + release_extension + spin_axis + arm_angle +
       vx0 + vy0 + vz0 + ax + ay + az + pfx_x + pfx_z +
       api_break_z_with_gravity + bat_win_exp + bat_score_diff +
       pitch_type + p_throws + if_fielding_alignment +
       of_fielding_alignment + on_1b + on_2b + on_3b + outs_when_up +
       n_thruorder_pitcher + n_priorpa_thisgame_player_at_bat,
     k = log(n))
# model m6 is still the best 

coef(m6) #extract coefficients
beta <- coef(m6)
#exponentiate coefficients
exp(beta)
#confidence intervals
confint(m6) #these are likelihood based!!!
exp(confint(m6))


m6_pred <- predict(m6, newdata = test.df, type = "response")

m6_roc  <- roc(response = test.df$DeltaPos, predictor = m6_pred, levels = c("0", "1"))
auc(m6_roc)
m6_roc # <- 0.8498
#################################
#odds ratio plot
#################################

b <- coef(m6)
V <- vcov(m6)
stopifnot(!any(is.na(b)))   # NA coefficients would mean sparse zone x strikes cells

zones <- levels(train.df$zone)

# For each zone and strike count, the log-odds change vs. 0 strikes is
# strikes{s} + zone{z}:strikes{s} (no interaction term for the reference zone)
rows <- list()
for (z in zones) {
  for (s in c("1", "2")) {
    L <- setNames(rep(0, length(b)), names(b))
    L[paste0("strikes", s)] <- 1
    int_name <- paste0("zone", z, ":strikes", s)
    if (int_name %in% names(b)) L[int_name] <- 1
    est <- sum(L * b)
    se  <- sqrt(drop(t(L) %*% V %*% L))
    rows[[length(rows) + 1]] <- data.frame(zone = z, strikes = s, est = est, se = se)
  }
}

or_df <- bind_rows(rows) %>%
  mutate(OR    = exp(est),
         lower = exp(est - 1.96 * se),
         upper = exp(est + 1.96 * se),
         zone  = factor(zone, levels = rev(zones)),
         strikes = factor(strikes, levels = c("1", "2"),
                          labels = c("1 strike vs. 0", "2 strikes vs. 0")))

or_df   # table of odds ratios and intervals

ggplot(or_df, aes(x = OR, y = zone)) +
  geom_vline(xintercept = 1, linetype = "dashed", color = "grey50") +
  geom_pointrange(aes(xmin = lower, xmax = upper), color = "steelblue") +
  facet_wrap(~ strikes) +
  scale_x_log10() +
  labs(title = "How the strike count changes the odds of a neutral/good pitch, by zone",
       subtitle = "Odds ratio vs. 0 strikes, with 95% Wald confidence intervals (model m6)",
       x = "Odds ratio (log scale)", y = "Zone") +
  theme_minimal()

#################################
# VISUALIZATION
################################

#Gernerative Ai used here
# PREDICTED PROBABILITIES FROM m6 (skip this block if `grid` already exists with p and n)
grid <- expand.grid(zone = levels(train.df$zone),
                    strikes = levels(train.df$strikes))
grid$p <- predict(m6, newdata = grid, type = "response")



cnt <- as.data.frame(table(zone = train.df$zone, strikes = train.df$strikes),
                     responseName = "n")

grid <- left_join(grid, cnt, by = c("zone", "strikes"))
grid$z <- as.numeric(as.character(grid$zone))

# GEOMETRY (catcher's view, matching the Statcast diagram)
# Outer box is 0-5 on both axes; the inner 3x3 strike zone spans 1-4.
# Zones 11-14 are the four quadrants of the outer box, drawn underneath.
#Gernerative Ai used here
geom_df <- bind_rows(
  # inner zones 1-9: row 0 is the top, col 0 is the left
  data.frame(z = 1:9) %>%
    mutate(col = (z - 1) %% 3, row = (z - 1) %/% 3,
           xmin = 1 + col, xmax = 2 + col,
           ymin = 3 - row, ymax = 4 - row,
           lx = (xmin + xmax) / 2, ly = (ymin + ymax) / 2,
           layer = "inner") %>%
    select(z, xmin, xmax, ymin, ymax, lx, ly, layer),
  # outer zones: 11 top-left, 12 top-right, 13 bottom-left, 14 bottom-right
  data.frame(z    = c(11, 12, 13, 14),
             xmin = c(0, 2.5, 0, 2.5),   xmax = c(2.5, 5, 2.5, 5),
             ymin = c(2.5, 2.5, 0, 0),   ymax = c(5, 5, 2.5, 2.5),
             lx   = c(0.5, 4.5, 0.5, 4.5),   # labels sit in the visible corners
             ly   = c(4.5, 4.5, 0.5, 0.5),
             layer = "outer")
)

plot_df <- inner_join(grid, geom_df, by = "z", relationship = "many-to-one")

outer_df <- filter(plot_df, layer == "outer")
inner_df <- filter(plot_df, layer == "inner")


#Gernerative Ai used here
# PLOT 1: HEATMAP
ggplot() +
  geom_rect(data = outer_df,
            aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax, fill = p),
            color = "grey30", linewidth = 0.6) +
  geom_rect(data = inner_df,
            aes(xmin = xmin, xmax = xmax, ymin = ymin, ymax = ymax, fill = p),
            color = "grey30", linewidth = 0.6) +
  geom_text(data = plot_df,
            aes(x = lx, y = ly, label = sprintf("%.0f%%\nn=%d", 100 * p, n)),
            size = 2.8) +
  facet_wrap(~ strikes,
             labeller = labeller(strikes = c("0" = "0 strikes",
                                             "1" = "1 strike",
                                             "2" = "2 strikes"))) +
  scale_fill_gradient2(low = "firebrick", mid = "white", high = "steelblue",
                       midpoint = 0.5, limits = c(0, 1),
                       name = "P(DeltaPos = 1)") +
  coord_equal() +
  theme_void() +
  labs(title = "Predicted chance a pitch is neutral/good for the batter",
       subtitle = "Model m6 (zone x strikes), catcher's view")

ggsave("zone_heatmapPresentation.png", width = 10, height = 4, dpi = 300)


