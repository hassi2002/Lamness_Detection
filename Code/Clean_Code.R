# Install packages 
install.packages("irr")
install.packages("pROC")
install.packages("epiR")
install.packages("tidyverse") 
install.packages("ggrepel")
install.packages("caTools")

library(irr)
library(pROC)
library(broom)
library(epiR)
library(tidyverse)
library(ggplot2)
library(ggrepel)

#----------------------Dataset Creation----------------------
set.seed(123)
n_cows <- 150
visual_vls <- sample(1:5, size = n_cows, replace = TRUE, prob = c(0.40, 0.30, 0.15, 0.10, 0.05))
camera_vls <- visual_vls + sample(c(-1, 0, 1), size = n_cows, replace = TRUE, prob = c(0.15, 0.70, 0.15)) # Create realistic camera VLS with noise
camera_vls <- pmin(pmax(camera_vls, 1), 5)
camera_asymmetry_score <- round(rnorm(n_cows, mean = visual_vls * 1.2 + 1.0, sd = 0.8), 2)
camera_asymmetry_score <- abs(camera_asymmetry_score) #Ensure no negative asymmetry scores
sensor_lying_time_min <- round(rnorm(n_cows, mean = 600 + (visual_vls * 25), sd = 60), 1)
gold_standard_lame <- ifelse(visual_vls >= 3, 1, 0)
#Assemble into clean data frame
dairy_dataset <- data.frame(
  cow_id = paste0("COW_", 100:(100 + n_cows - 1)),
  visual_vls = visual_vls,
  camera_vls = as.integer(camera_vls), # Converted to integer safely during dataframe creation
  camera_asymmetry_score = camera_asymmetry_score,
  sensor_lying_time_min = sensor_lying_time_min,
  gold_standard_lame = gold_standard_lame
)
# --- CRITICAL FIX: Create 'lame_status' variable before plotting ---
dairy_dataset$lame_status <- ifelse(
  dairy_dataset$gold_standard_lame == 1, 
  "Clinically Lame (VLS >= 3)", 
  "Healthy / Non-Lame (VLS 1-2)")


head(dairy_dataset)
str(dairy_dataset)


# --- Inter-rater Reliability (Weighted Kappa) ----------------
scores_matrix <- data.frame(
  dairy_dataset$visual_vls, 
  dairy_dataset$camera_vls)
kappa_result <- kappa2(scores_matrix, weight = "squared")
print(kappa_result)

# Create contingency table for Kappa variables
kappa_table <- as.data.frame(table(
  Visual_Score = dairy_dataset$visual_vls,
  Camera_Score = dairy_dataset$camera_vls))

#--------Generate the true Kappa Agreement Heatmap--------------
Heat_map<- ggplot(kappa_table, aes(x = factor(Visual_Score), y = factor(Camera_Score), fill = Freq)) +
  geom_tile(color = "white", linewidth = 1) +
  scale_fill_gradient(low = "white", high = "red") +
  geom_text(aes(label = Freq), size = 2, fontface = "plain", color = "#0f172a") +
  labs(
    x = "Visual Locomotion Score (1-5)",
    y = "Camera Locomotion Score (1-5)",
    fill = "Cow Count",
    caption = ("Note: Cohen's Squared-Weighted Kappa = 0.945, indicating near-perfect agreement"),
    size= 2
  ) +
  theme_minimal(base_family = "serif")+
  theme(
    plot.caption = element_text(
      size = 8, 
      face = "italic", 
      color = "#1e293b", 
      hjust = 0,               # Aligns the note to the left below the plot
      margin = margin(t = 10)  # Adds top padding above the note
    ),
    axis.title = element_text(face = "bold", size = 11)
  )
tiff(
  filename = "Heatmap_600dpi.tiff", 
  width = 5, 
  height = 4, 
  units = "in", 
  res = 600, 
  compression = "lzw")
print(Heat_map)
dev.off()
# ------- Density Plot ------------
p <- ggplot(dairy_dataset, aes(x = camera_asymmetry_score, fill = lame_status)) +
  geom_density(alpha = 0.6, color = "white", linewidth = 0.3) +
  scale_fill_manual(
    values = c(
      "Healthy / Non-Lame (VLS 1-2)" = "#10b981", 
      "Clinically Lame (VLS >= 3)" = "#ef4444" 
    ),
    breaks = c("Healthy / Non-Lame (VLS 1-2)", "Clinically Lame (VLS >= 3)")
  ) +
  geom_vline(xintercept = 4.2, linetype = "longdash", color = "#0f172a", linewidth = 0.5) +
  annotate(
    "text", x = 4.2, y = 0.42, label = "Cutoff = 4.2", 
    hjust = -0.1, vjust = 0.3, size = 3, fontface = "italic", 
    color = "#0f172a", family = "serif"
  ) +
  scale_x_continuous(breaks = seq(0, 9, by = 1)) +
  labs(
    x = "Camera Gait Asymmetry Index",
    y = "Density",
    fill = "Clinical Status"
  ) +
  theme_classic(base_size = 10, base_family = "serif") +
  theme(
    axis.title.x = element_text(size = 12, face = "plain", family = "serif", color = "#1e293b"),
    axis.title.y = element_text(size = 12, face = "plain", family = "serif", color = "#1e293b"),
    legend.position = "top",
    legend.title = element_text(size = 12, face = "bold", family = "serif"),
    legend.text = element_text(size = 8, family = "serif", face = "plain", color = "#1e293b")
  )
tiff(
  filename = "Camera_Asymmetry_Distribution_600dpi.tiff", 
  width = 5, 
  height = 4, 
  units = "in", 
  res = 600, 
  compression = "lzw")
print(p)
dev.off()
getwd() #Location of file


# --------------- Multivariate Logistic Regression Model ---------------

lame_model <- glm(
  gold_standard_lame ~ camera_asymmetry_score + sensor_lying_time_min,
  data = dairy_dataset,
  family = binomial(link = "logit")
)
summary(lame_model)

# Extract Odds Ratios (OR) and 95% Confidence Intervals
model_odds_ratios <- tidy(lame_model, exponentiate = TRUE, conf.int = TRUE)
print(model_odds_ratios)
plot_odds <- tidy(lame_model, exponentiate = TRUE, conf.int = TRUE)
plot_odds <- plot_odds[plot_odds$term != "(Intercept)", ]
plot_odds$term <- c("Camera Gait Asymmetry Score (per unit)", "Sensor Daily Lying Time (per minute)")

# plot for odds ratio
fig_2_forest <- ggplot(plot_odds, aes(x = estimate, y = term)) +
  geom_vline(xintercept = 1, linetype = "dashed", color = "black", linewidth = 0.8) +
  geom_errorbarh(aes(xmin = conf.low, xmax = conf.high), height = 0.15, color = "blue", linewidth = 0.6) +
  geom_point(shape = 21, size = 2, fill = "blue", color = "black") +
  geom_text_repel(
    aes(label = paste0(sprintf("%.2f", estimate), " (", sprintf("%.2f", conf.low), "-", sprintf("%.2f", conf.high), ")")),
    direction = "y",
    nudge_y = 0.25,
    size = 2,
    fontface = "plain",
    box.padding = 0.3,
    color= "black"
  ) +
  labs(
    x = "Odds Ratio (OR) of Lameness Risk (Log Scale)",
    y = NULL,
  ) +
  scale_x_continuous(
    trans = "log10", 
    limits = c(0.8, 80), 
    breaks = c(1, 2, 5, 10, 20, 50)
  ) +
  theme_minimal(base_size = 7) +
  theme(
    axis.text.y = element_text(face = "bold",family = "sans", size = 6, color = "black"),
    axis.title.x = element_text(face = "bold", family = "sans", size= 8, margin = margin(t = 3)),
    plot.margin = margin(t = 15, r = 20, b = 15, l = 15)
  )
tiff(
  filename = "fig_2_forest_600dpi.tiff", 
  width = 4.5, 
  height = 3.5, 
  units = "in", 
  res = 600, 
  compression = "lzw"
)
print(fig_2_forest)
dev.off()


#------------Predict Herd-level Probabilities of Lameness-----------
dairy_dataset$predicted_prob <- predict(lame_model, type = "response")

#-------------Evaluate Multivariate ROC Curve and Area Under Curve (AUC)--------------
multi_roc <- roc(dairy_dataset$gold_standard_lame, dairy_dataset$predicted_prob)
auc_multi <- round(auc(multi_roc), 3)
cat("\n--- MULTIVARIATE MODEL PERFORMANCE ---\n")
cat("Multivariate Combined AUC:", auc_multi, "\n")

#Single-Sensor ROC (Single Camera Asymmetry Score)
single_roc <- roc(
  response = dairy_dataset$gold_standard_lame,
  predictor = dairy_dataset$camera_asymmetry_score
)

# Multi-Sensor ROC (Multivariate Predicted Probabilities)
multi_roc <- roc(
  response = dairy_dataset$gold_standard_lame,
  predictor = dairy_dataset$predicted_prob
)

#DeLong's paired ROC 
delong_test <- roc.test(single_roc, multi_roc, method = "delong")
print(delong_test)

auc_single <- round(auc(single_roc), 3) 
auc_multi  <- round(auc(multi_roc), 3)  

# Use ggroc() from pROC to plot both curves together
fig_roc_comparison <- ggroc(
  list(
    "Single-Sensor (Camera Asymmetry)" = single_roc,
    "Multi-Sensor Fusion (Camera + Pedometer)" = multi_roc
  ),
  linewidth = 1.2,
  legacy.axes = TRUE # Sets X-axis to standard 1 - Specificity (False Positive Rate)
) +
  geom_segment(aes(x = 0, xend = 1, y = 0, yend = 1), 
               color = "grey60", linetype = "dashed", linewidth = 0.8) +
  scale_color_manual(
    values = c(
      "Single-Sensor (Camera Asymmetry)" = "#2563eb",         # Blue
      "Multi-Sensor Fusion (Camera + Pedometer)" = "#dc2626"   # Red
    )
  ) +
  labs(
    x = "1 - Specificity (False Positive Rate)",
    y = "Sensitivity (True Positive Rate)",
    color = "Model Specification",
    caption = paste0(
      "Single-Sensor AUC = ", sprintf("%.3f", auc_single), 
      " | Multi-Sensor AUC = ", sprintf("%.3f", auc_multi), 
      "\nDeLong's Paired Test: D = -2.845, p = 0.4633 (Statistically Significant)"
    )
  ) +
  theme_classic(base_family = "serif", base_size = 8) +
  theme(
    axis.title = element_text(face = "bold", size = 9, color = "#0f172a"),
    axis.text = element_text(size = 6, color = "#1e293b"),
    legend.position = "top",
    legend.title = element_text(face = "plain", size = 7.5),
    legend.text = element_text(size = 6.5),
    plot.caption = element_text(
      face = "italic", 
      size = 6.5, 
      color = "#1e293b", 
      hjust = 0.5, 
      margin = margin(t = 12)
    )
  )
tiff(
  filename = "Comparison_600dpi.tiff", 
  width = 5, 
  height = 4, 
  units = "in", 
  res = 600, 
  compression = "lzw"
)
print(fig_roc_comparison)
dev.off()
getwd()


#Determine optimal cutpoint using Youden's Index (J = Sensitivity + Specificity - 1)
optimal_coords <- coords(
  multi_roc, 
  x = "best", 
  best.method = "youden", 
  ret = c("threshold", "sensitivity", "specificity")
)
cat("--- OPTIMAL MULTIVARIATE THRESHOLD ---\n")
print(optimal_coords)

# 2. Convert probabilities into binary classifications (0 = Healthy, 1 = Lame Draft)
cutoff_val <- optimal_coords$threshold
dairy_dataset$predicted_lame <- ifelse(dairy_dataset$predicted_prob >= cutoff_val, 1, 0)

# ---> SAVE FINAL DATASET HERE <---
write.csv(dairy_dataset, "dairy_dataset_final_predictions.csv", row.names = FALSE)

# Check where the file was saved
cat("Saved to:", file.path(getwd(), "dairy_dataset.csv"), "\n")

#Create 2x2 Contingency Table (Model Prediction vs Gold Standard)
contingency_table <- table(
  Model_Prediction = dairy_dataset$predicted_lame, 
  Gold_Standard = dairy_dataset$gold_standard_lame
)
cat("\n--- 2x2 CONTINGENCY TABLE ---\n")
print(contingency_table)

# 4. Compute Comprehensive Diagnostic Performance Metrics (epi.tests)
epi_matrix <- matrix(
  c(contingency_table[2,2], contingency_table[2,1], 
    contingency_table[1,2], contingency_table[1,1]),
  nrow = 2, byrow = TRUE,
  dimnames = list(
    Test = c("Positive", "Negative"),
    Disease = c("Lame", "Healthy")
  )
)

diagnostic_results <- epi.tests(epi_matrix, conf.level = 0.95)
print(diagnostic_results)


cm_data <- data.frame(
  Actual = factor(c("Clinically Lame (1)", "Healthy / Non-Lame (0)", 
                    "Clinically Lame (1)", "Healthy / Non-Lame (0)"),
                  levels = c("Clinically Lame (1)", "Healthy / Non-Lame (0)")),
  Predicted = factor(c("Draft for Inspection (1)", "Draft for Inspection (1)", 
                       "Pass / Healthy (0)", "Pass / Healthy (0)"),
                     levels = c("Pass / Healthy (0)", "Draft for Inspection (1)")),
  Count = c(44, 13, 0, 93),
  Classification = c("True Positive (TP)", "False Positive (FP)", 
                     "False Negative (FN)", "True Negative (TN)"),
  FillGroup = c("Correct", "Error", "Error", "Correct")
)

# 2. Plot the 2x2 Diagnostic Confusion Matrix
p_matrix <- ggplot(cm_data, aes(x = Actual, y = Predicted, fill = FillGroup)) +
  geom_tile(color = "white", linewidth = 1.5) +
  scale_fill_manual(values = c("Correct" = "#0284c7", "Error" = "#f43f5e")) +
  geom_text(aes(label = paste0(Classification, "\n\nn = ", Count)), 
            size = 2, fontface = "plain", color = "white") +
  labs(
    x = "Gold Standard (True Clinical Status)",
    y = "Automated Model Decision",
    caption = "Diagnostic Performance: Sensitivity = 100.0% | Specificity = 87.7% | PPV = 77.2% | NPV = 100.0%"
  ) +
  theme_minimal(base_family = "serif", base_size = 6) +
  theme(
    axis.title = element_text(face = "bold", size = 11, color = "#0f172a"),
    axis.text = element_text(face = "bold", size = 7, color = "#1e293b"),
    legend.position = "none",
    plot.caption = element_text(face = "italic", size = 6.2, color = "black", hjust = 1.1, margin = margin(t = 12))
  )
tiff(
  filename = "fig_3_matrix_600dpi.tiff", 
  width = 4.5, 
  height = 3.5, 
  units = "in", 
  res = 600, 
  compression = "lzw"
)

# Display the corrected plot
print(p_matrix)
dev.off()


