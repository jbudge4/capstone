library(dplyr)
library(ggplot2)

# Read the fields needed for the story-level analysis.
writers <- haven::read_dta(
  "already_processed_data/creators.dta",
  col_select = c(story_id, condition, dat)
)
reader_ratings <- haven::read_dta(
  "already_processed_data/evaluators_stories.dta",
  col_select = c(story_id, eval_novel_index)
)

# Average readers' novelty scores so each story has one outcome.
story_ratings <- reader_ratings |>
  group_by(story_id) |>
  summarise(novelty = mean(eval_novel_index, na.rm = TRUE), .groups = "drop")

# The writer file defines which stories are eligible for the analysis.
stories <- writers |>
  left_join(story_ratings, by = "story_id") |>
  transmute(
    story_id,
    ai_group = factor(
      as.numeric(condition),
      levels = c(1, 2, 3),
      labels = c("No AI", "One AI idea", "Up to five AI ideas")
    ),
    baseline_creativity = dat,
    novelty
  )

# Use this same complete-case sample for the descriptives and later models.
analysis_data <- stories |>
  filter(!is.na(baseline_creativity), !is.na(ai_group), !is.na(novelty))

# Table 1: sample size, mean, and standard deviation by assigned group.
group_summary <- analysis_data |>
  group_by(ai_group) |>
  summarise(
    n = n(),
    mean_creativity = mean(baseline_creativity),
    sd_creativity = sd(baseline_creativity),
    mean_novelty = mean(novelty),
    sd_novelty = sd(novelty),
    .groups = "drop"
  )

# Figure 1: spread dots sideways so more stories are visible.
novelty_by_group <- ggplot(analysis_data, aes(x = ai_group, y = novelty)) +
  geom_point(
    position = position_jitter(width = 0.14, height = 0, seed = 9401),
    colour = "#26718A", alpha = 0.50, size = 1.9
  ) +
  stat_summary(fun = mean, geom = "point", shape = 18, size = 4) +
  scale_y_continuous(breaks = 1:9, limits = c(1, 9)) +
  labs(
    x = "Assigned AI access",
    y = "Mean reader-rated novelty (1–9)"
  ) +
  theme_minimal(base_size = 12) +
  theme(panel.grid.major.x = element_blank(), panel.grid.minor = element_blank())

# Fit the three models to the same stories, adding one term at each step.
model1 <- lm(novelty ~ baseline_creativity, data = analysis_data)
model2 <- lm(novelty ~ baseline_creativity + ai_group, data = analysis_data)
model3 <- lm(novelty ~ baseline_creativity * ai_group, data = analysis_data)

# Compare each model with the one immediately before it.
ai_group_test <- anova(model1, model2)
interaction_test <- anova(model2, model3)

# Table 2: the second row of each F-test contains the comparison.
model_comparison <- data.frame(
  model = c("1. Baseline creativity", "2. Add assigned AI group", "3. Add interaction"),
  adjusted_r2 = c(
    summary(model1)$adj.r.squared,
    summary(model2)$adj.r.squared,
    summary(model3)$adj.r.squared
  ),
  aic = c(AIC(model1), AIC(model2), AIC(model3)),
  bic = c(BIC(model1), BIC(model2), BIC(model3)),
  df1 = c(NA, ai_group_test$Df[2], interaction_test$Df[2]),
  df2 = c(NA, ai_group_test$Res.Df[2], interaction_test$Res.Df[2]),
  f_value = c(NA, ai_group_test$F[2], interaction_test$F[2]),
  p_value = c(NA, ai_group_test[["Pr(>F)"]][2], interaction_test[["Pr(>F)"]][2])
)

# Part 3: use plot(model2, which = 1) to revisit the residual spread check.
# The normal Q–Q plot is the diagnostic figure in the report.
plot_model2_qq <- function() {
  old_margins <- par(mar = c(4, 4, 0.75, 0.75))
  on.exit(par(old_margins))

  plot(
    model2,
    which = 2,
    caption = rep("", 6),
    sub.caption = "",
    id.n = 0,
    pch = 16,
    col = "grey35",
    cex = 0.7,
    las = 1,
    bty = "l"
  )
}

if (interactive()) {
  plot_model2_qq()
}

# Table 3: coefficients and confidence intervals from the selected model.
model2_coefficients <- coef(summary(model2))
model2_intervals <- confint(model2)
model2_estimates <- data.frame(
  term = c(
    "Intercept", "Baseline creativity",
    "One AI idea vs. no AI", "Up to five AI ideas vs. no AI"
  ),
  estimate = model2_coefficients[, "Estimate"],
  lower_95 = model2_intervals[, 1],
  upper_95 = model2_intervals[, 2],
  p_value = model2_coefficients[, "Pr(>|t|)"],
  row.names = NULL
)

# Figure 3: plot Model 2's fitted score for each story by assigned AI group.
model2_predictions <- analysis_data |>
  mutate(predicted_novelty = fitted(model2))

predicted_novelty_plot <- ggplot(
  model2_predictions,
  aes(x = baseline_creativity, y = predicted_novelty, linetype = ai_group)
) +
  geom_line(linewidth = 0.9) +
  labs(
    x = "Baseline creativity (DAT score)",
    y = "Predicted novelty (points)",
    linetype = "Assigned AI access"
  ) +
  theme_minimal(base_size = 12) +
  theme(legend.position = "bottom", panel.grid.minor = element_blank())
