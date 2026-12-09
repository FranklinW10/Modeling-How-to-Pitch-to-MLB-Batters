library(randomForest)
library(pROC)

# Random forest test predictions (tuned forest saved by the RF script)
source("Project2/Project2_Lasso_Ridge.R") 


#Gernerative Ai used here
roc_to_df <- function(roc_obj, name) {
  data.frame(
    Model       = paste0(name, " (AUC = ", round(as.numeric(auc(roc_obj)), 3), ")"),
    Specificity = roc_obj$specificities,
    Sensitivity = roc_obj$sensitivities
  )
}

roc_all <- rbind(
  roc_to_df(rocCurve,    "Random forest"),
  roc_to_df(mle_int_rocCurve,   "Logistic (MLE)"),
  roc_to_df(lasso_int_rocCurve, "Lasso"),
  roc_to_df(ridge_int_rocCurve, "Ridge")
)

if (!exists("rocCurve")) {
  library(randomForest)
  final_rest <- readRDS("project2/final_rest.rds")
  rf_pred <- predict(final_rest, test.df, type = "prob")[, "1"]
  rocCurve <- roc(response  = as.factor(test.df$DeltaPos),
                  predictor = rf_pred,
                  levels    = c("0", "1"))
}

# Run this if you want to see RIDGE LASSO MLE along with the 3 with the interaction term on the same graph
roc_all <- rbind(
  roc_to_df(rocCurve,       "Random forest"),
  roc_to_df(mle_int_rocCurve,   "Logistic_interaction (MLE)"),
  roc_to_df(lasso_int_rocCurve, "Lasso_interaction "),
  roc_to_df(ridge_int_rocCurve, "Ridge_interaction "),
  roc_to_df(mle_rocCurve,   "Logistic (MLE)"),
  roc_to_df(lasso_rocCurve, "Lasso"),
  roc_to_df(ridge_rocCurve, "Ridge")
)

#Puts all the curves onto one graph
ggplot(roc_all, aes(x = 1 - Specificity, y = Sensitivity, color = Model)) + 
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "grey60") +
  geom_line(linewidth = 1) +
  scale_color_brewer(palette = "Set1") +
  coord_equal() +
  labs(title = "Test-set ROC curves: random forest vs. penalized logistic models",
       x = "1 - Specificity (false positive rate)",
       y = "Sensitivity (true positive rate)",
       color = NULL) +
  theme_minimal() +
  theme(legend.position = "bottom")
ggsave("roc_comparison_int_plus_nonInt.png", width = 8, height = 6, dpi = 300)

#####################################################################
best_pt <- function(roc_obj, name) {
  b <- as.data.frame(coords(roc_obj, "best", best.method = "youden",
                            ret = c("threshold", "specificity", "sensitivity")))[1, ]
  data.frame(Model       = name,
             pi_star     = b$threshold,
             Specificity = b$specificity,
             Sensitivity = b$sensitivity,
             AUC         = as.numeric(auc(roc_obj)))
}

all_models <- list("Random forest"       = rocCurve,
                   "MLE + interaction"   = mle_int_rocCurve,
                   "Lasso + interaction" = lasso_int_rocCurve,
                   "Ridge + interaction" = ridge_int_rocCurve,
                   "MLE"                 = mle_rocCurve,
                   "Lasso"               = lasso_rocCurve,
                   "Ridge"               = ridge_rocCurve)

# To declutter the slide, keep only the forest and the interaction models:
# all_models <- all_models[1:4]

best_all <- bind_rows(lapply(names(all_models),
                             function(nm) best_pt(all_models[[nm]], nm))) %>%
  mutate(Model = factor(Model, levels = names(all_models)))
best_all

roc_all <- bind_rows(lapply(names(all_models), function(nm) {
  data.frame(Model       = factor(nm, levels = names(all_models)),
             Specificity = all_models[[nm]]$specificities,
             Sensitivity = all_models[[nm]]$sensitivities)
}))

# Legend labels with AUC and pi*
lab_all <- setNames(sprintf("%s (AUC = %.3f, \u03C0* = %.3f)",
                            best_all$Model, best_all$AUC, best_all$pi_star),
                    best_all$Model)

shape_vals <- c(23, 21, 22, 24, 25, 3, 4)[seq_along(all_models)]
names(shape_vals) <- names(all_models)

p_all <- ggplot(roc_all, aes(x = 1 - Specificity, y = Sensitivity, color = Model)) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "grey60") +
  geom_line(linewidth = 1) +
  geom_point(data = best_all,
             aes(x = 1 - Specificity, y = Sensitivity, color = Model, shape = Model),
             size = 3.5, stroke = 1.2, fill = "white") +
  scale_color_brewer(palette = "Set1", labels = lab_all) +
  scale_shape_manual(values = shape_vals, labels = lab_all) +
  coord_equal() +
  labs(title = "Test-set ROC curves with best cutoff (\u03C0*) marked",
       x = "1 - Specificity (false positive rate)",
       y = "Sensitivity (true positive rate)",
       color = NULL, shape = NULL) +
  theme_minimal() +
  theme(legend.position = "bottom", legend.direction = "vertical")

p_all
ggsave("roc_comparison_int_plus_nonInt.png", p_all, width = 8, height = 8, dpi = 300)

# Rows for a slide table
cat(sprintf("%s & %.3f & %.3f & %.0f\\%% & %.0f\\%% \\\\\n",
            best_all$Model, best_all$AUC, best_all$pi_star,
            100 * best_all$Sensitivity, 100 * best_all$Specificity),
    sep = "")

