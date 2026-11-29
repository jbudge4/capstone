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
