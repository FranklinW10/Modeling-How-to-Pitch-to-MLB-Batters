library(pROC)
library(dplyr)
library(ggplot2)

# Best cutoff (Youden) and its sensitivity/specificity for one ROC curve
best_pt <- function(roc_obj, name) {
  b <- as.data.frame(coords(roc_obj, "best", best.method = "youden",
                            ret = c("threshold", "specificity", "sensitivity")))[1, ]
  data.frame(Model       = name,
             pi_star     = b$threshold,
             Specificity = b$specificity,
             Sensitivity = b$sensitivity,
             AUC         = as.numeric(auc(roc_obj)))
}

models_int <- list("MLE + interaction"   = mle_int_rocCurve,
                   "Lasso + interaction" = lasso_int_rocCurve,
                   "Ridge + interaction" = ridge_int_rocCurve)

best_int_df <- bind_rows(lapply(names(models_int),
                                function(nm) best_pt(models_int[[nm]], nm)))
best_int_df

# Curves
roc_int_data <- bind_rows(lapply(names(models_int), function(nm) {
  data.frame(Model       = nm,
             Specificity = models_int[[nm]]$specificities,
             Sensitivity = models_int[[nm]]$sensitivities)
}))

# Legend labels with AUC and pi*
lab_int <- setNames(sprintf("%s (AUC = %.3f, \u03C0* = %.3f)",
                            best_int_df$Model, best_int_df$AUC, best_int_df$pi_star),
                    best_int_df$Model)

p_int <- ggplot(roc_int_data, aes(x = 1 - Specificity, y = Sensitivity, color = Model)) +
  geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "grey60") +
  geom_line(linewidth = 1) +
  geom_point(data = best_int_df,
             aes(x = 1 - Specificity, y = Sensitivity, color = Model, shape = Model),
             size = 4, stroke = 1.2, fill = "white") +
  scale_color_brewer(palette = "Set1", labels = lab_int) +
  scale_shape_manual(values = c("MLE + interaction" = 21,
                                "Lasso + interaction" = 22,
                                "Ridge + interaction" = 24),
                     labels = lab_int) +
  coord_equal() +
  labs(title = "Test-set ROC curves with interaction, best cutoff (\u03C0*) marked",
       x = "1 - Specificity (false positive rate)",
       y = "Sensitivity (true positive rate)",
       color = NULL, shape = NULL) +
  theme_minimal() +
  theme(legend.position = "bottom", legend.direction = "vertical")

p_int
ggsave("roc_interaction_best_cutoff.png", p_int, width = 8, height = 7, dpi = 300)

# Rows for the slide table
cat(sprintf("%s & %.3f & %.3f & %.0f\\%% & %.0f\\%% \\\\\n",
            best_int_df$Model, best_int_df$AUC, best_int_df$pi_star,
            100 * best_int_df$Sensitivity, 100 * best_int_df$Specificity),
    sep = "")

# Or write them to a file for \input{roc_int_rows.tex}
writeLines(sprintf("%s & %.3f & %.3f & %.0f\\%% & %.0f\\%% \\\\",
                   best_int_df$Model, best_int_df$AUC, best_int_df$pi_star,
                   100 * best_int_df$Sensitivity, 100 * best_int_df$Specificity),
           "roc_int_rows.tex")

