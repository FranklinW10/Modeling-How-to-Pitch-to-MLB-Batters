library(pROC)
library(dplyr)
library(ggplot2)

# Best cutoff and its sensitivity/specificity for one ROC curve
best_pt <- function(roc_obj, name) {
  b <- as.data.frame(coords(roc_obj, "best", best.method = "youden",
                            ret = c("threshold", "specificity", "sensitivity")))[1, ]
  data.frame(Model       = name,
             pi_star     = b$threshold,
             Specificity = b$specificity,
             Sensitivity = b$sensitivity,
             AUC         = as.numeric(auc(roc_obj)))
}

models <- list("MLE"   = mle_rocCurve,
               "Lasso" = lasso_rocCurve,
               "Ridge" = ridge_rocCurve)

best_df <- bind_rows(lapply(names(models), function(nm) best_pt(models[[nm]], nm)))
best_df

# Curves, with AUC in the legend label so no hand-placed text is needed
roc_data <- bind_rows(lapply(names(models), function(nm) {
  data.frame(Model       = nm,
             Specificity = models[[nm]]$specificities,
             Sensitivity = models[[nm]]$sensitivities)
}))

lab <- setNames(sprintf("%s (AUC = %.3f, \u03C0* = %.3f)",
                        best_df$Model, best_df$AUC, best_df$pi_star),
                best_df$Model)

ggplot(roc_data, aes(x = 1 - Specificity, y = Sensitivity, color = Model)) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "grey60") +
  geom_line(linewidth = 1) +
  geom_point(data = best_df,
             aes(x = 1 - Specificity, y = Sensitivity, color = Model, shape = Model),
             size = 4, stroke = 1.2, fill = "white") +
  scale_color_brewer(palette = "Set1", labels = lab) +
  scale_shape_manual(values = c(MLE = 21, Lasso = 22, Ridge = 24), labels = lab) +
  coord_equal() +
  labs(title = "Test-set ROC curves with best cutoff (\u03C0*) marked",
       x = "1 - Specificity (false positive rate)",
       y = "Sensitivity (true positive rate)",
       color = NULL, shape = NULL) +
  theme_minimal() +
  theme(legend.position = "bottom", legend.direction = "vertical")
ggsave("roc_logistic_best_cutoff.png", width = 8, height = 6, dpi = 300)

# Rows to paste into the table on slide 13
cat(sprintf("%s & %.3f & %.3f & %.0f\\%% & %.0f\\%% \\\\\n",
            best_df$Model, best_df$AUC, best_df$pi_star,
            100 * best_df$Sensitivity, 100 * best_df$Specificity),
    sep = "")

