# 01_eda_redundancy.R
# Exploratory checks used to decide which columns to drop in 02_cleaning.R.
# Not part of the cleaning pipeline. Run on the RAW data.

library(dplyr)

Arraez <- read.csv("project2/data/arraez_data.csv")

dim(Arraez)
summary(Arraez)

# Build the target so points can be colored by it
Arraez <- Arraez %>%
  mutate(DeltaPos = ifelse(delta_run_exp >= 0, 1, 0))

head(Arraez)
names(Arraez)

######################################
# PAIRS PLOTS BY GROUP
######################################

groups <- list(
  speed_and_spin = c("release_speed", "release_spin_rate",
                     "spin_axis", "release_extension", "arm_angle"),
  release_point  = c("release_pos_x", "release_pos_y", "release_pos_z",
                     "vx0", "vy0", "vz0"),
  movement       = c("pfx_x", "pfx_z", "ax", "ay", "az",
                     "api_break_z_with_gravity", "api_break_x_arm",
                     "api_break_x_batter_in"),
  location_and_context = c("plate_x", "plate_z", "balls", "strikes",
                           "outs_when_up", "inning", "pitch_number",
                           "at_bat_number", "bat_win_exp", "bat_score_diff",
                           "n_thruorder_pitcher",
                           "n_priorpa_thisgame_player_at_bat",
                           "pitcher_days_since_prev_game")
)

pt_cols <- c("0" = rgb(1, 0, 0, 0.25),   # red  = DeltaPos 0
             "1" = rgb(0, 0, 1, 0.25))   # blue = DeltaPos 1

for (nm in names(groups)) {
  d <- Arraez[, groups[[nm]]]
  pairs(d,
        main = nm,
        pch = 16, cex = 0.4,
        col = pt_cols[as.character(Arraez$DeltaPos)],
        gap = 0.3)
}

#Get rid of effective speed
#get rid of apibreak_x_batter_in and api_break_x_arm

######################################
# ALL PHYSICS COLUMNS AT ONCE
######################################

phys_cols <- c(
  "release_speed", "release_spin_rate", "spin_axis",
  "release_pos_x", "release_pos_z", "release_extension",
  "pfx_x", "pfx_z", "plate_x", "plate_z",
  "vx0", "vy0", "vz0",
  "ax", "ay", "az",
  "api_break_z_with_gravity"
)

# sample rows so the 17x17 grid renders quickly; use the same indices for the colors
set.seed(1)
idx <- sample(nrow(Arraez), min(3000, nrow(Arraez)))

pairs(Arraez[idx, phys_cols],
      pch = 16, cex = 0.4,
      col = pt_cols[as.character(Arraez$DeltaPos[idx])],
      gap = 0.3)

######################################
# REDUNDANT PAIRS ZOOMED IN
######################################

redundant_cols <- c(
  "release_speed", "vy0",                       # speed group
  "pfx_x", "ax",                                # horizontal movement group
  "pfx_z", "az", "api_break_z_with_gravity"     # vertical movement group
)

pairs(Arraez[idx, redundant_cols],
      pch = 16, cex = 0.5,
      col = pt_cols[as.character(Arraez$DeltaPos[idx])],
      gap = 0.3)

#get rid of relese_speed, use vy0 instead

######################################
# NULL VALUE CHECKS
######################################

sort(colSums(is.na(Arraez)), decreasing = TRUE)

# is DeltaPos itself affected?
sum(is.na(Arraez$DeltaPos))

#pitcher_days_since_prev_game                        arm_angle                release_extension 
#340                              142                                2 

Arraez[is.na(Arraez$release_extension), ]

mean(Arraez$release_extension, na.rm = TRUE)   # -> 6.423377
mean(Arraez$arm_angle, na.rm = TRUE)           # -> 36.89541

######################################
# STRUCTURE CHECKS
######################################

str(Arraez)
names(Arraez)[sapply(Arraez, is.character)]