rm(list = ls())

library(ggplot2) #visualizations


library(randomForest) #to fit random forest 
library(tidymodels) # for professional exploratory graphics
library(rpart)
library(rpart.plot)
library(tidyverse) #build/tune random forest model with cross validation
library(pROC) # roc curves

library(dplyr)  
library(reshape2) #for melting data frame (wide to long)
Arraez <- read.csv("project2/data/arraez_data.csv")

# DATA CLEANING
#Variable we are trying to predict, if delta run expectancy is + or -

#Getting rid of obviously meaningless columns,

#Here are the ones we for sure want to get rid of
# deprecated / empty
# results of the pitch / play
# bat tracking
# constant / redundant
# future info
#other columns that don't really make sense to include

#pitch_type,release_speed,release_pos_x,release_pos_z,zone,p_throws,balls,strikes,pfx_x,pfx_z,plate_x,plate_z,on_3b,on_2b,on_1b,outs_when_up,inning,vx0,vy0,vz0,ax,ay,az,effective_speed,release_spin_rate
#release_extension,release_pos_y,at_bat_number,pitch_number,if_fielding_alignment,of_fielding_alignment,spin_axis,bat_win_exp,bat_score_diff,n_thruorder_pitcher,n_priorpa_thisgame_player_at_bat,pitcher_days_since_prev_game,
#api_break_z_with_gravity,api_break_x_arm,api_break_x_batter_in,arm_angle, DeltaPos

keep_cols <- c(
  "pitch_type", "release_pos_x", "release_pos_z", "zone",
  "p_throws", "balls", "strikes", "pfx_x", "pfx_z", "plate_x", "plate_z",
  "on_3b", "on_2b", "on_1b", "outs_when_up", "inning",
  "vx0", "vy0", "vz0", "ax", "ay", "az",
  "release_spin_rate",
  "release_extension", "release_pos_y", "at_bat_number", "pitch_number",
  "if_fielding_alignment", "of_fielding_alignment", "spin_axis",
  "bat_win_exp", "bat_score_diff", "n_thruorder_pitcher",
  "n_priorpa_thisgame_player_at_bat",
  "api_break_z_with_gravity",
  "arm_angle",
  "DeltaPos"
)
to_flag <- function(x) if (anyNA(x)) as.integer(!is.na(x)) else x


Arraez <- Arraez%>%
  mutate(DeltaPos=ifelse(delta_run_exp>=0,1,0))%>% #Foul balls with 2 strikes are what result in a delta_run_exp of 0. I'm going to say this is a positive event for the batter
  #rather than a negative one, as it makes the pitcher throw another pitch tiring them out and giving your team more information
  mutate(
    on_1b = to_flag(on_1b),
    on_2b = to_flag(on_2b),
    on_3b = to_flag(on_3b)
  )%>%
  # target is built, drop its source
  select(any_of(keep_cols))

#The following are taken out becasue of data redundency:
#Get rid of effective speed
#get rid of apibreak_x_batter_in and api_break_x_arm
#get rid of relese_speed, use vy0 instead

######################################
#FIND NULL VALUES

# is DeltaPos itself affected?

# Drop the 14 null rows
Arraez <- Arraez[!is.na(Arraez$DeltaPos), ]

#pitcher_days_since_prev_game                        arm_angle                release_extension 
#340                              142                                2 

# just fill these 2 in with average release extension

#just drop pitcher days since previous game, arm angle seems important though

# fill in the arm angle with the average too.

Arraez$release_extension[is.na(Arraez$release_extension)] <- 6.423377

Arraez$arm_angle[is.na(Arraez$arm_angle)] <-36.89541

#########################################
#Check for rare entries
########################################
table(Arraez$pitch_type)
table(Arraez$inning)
table(Arraez$n_priorpa_thisgame_player_at_bat)

Arraez <- Arraez %>%
  filter(!pitch_type %in% c("EP", "PO", "FO")) %>% #These pitches are very rare and probably dont encapsolate data well
  droplevels()

table(Arraez$pitch_type)   # EP and PO should be gone
nrow(Arraez)

#########################################
#factor data 
########################################

fac_cols <- c("balls", "strikes", "outs_when_up", "zone", "DeltaPos", "pitch_type", "p_throws", "on_3b", 
              "on_2b", "on_1b", "inning","if_fielding_alignment","of_fielding_alignment",
              "n_thruorder_pitcher","n_priorpa_thisgame_player_at_bat")

Arraez[fac_cols] <- lapply(Arraez[fac_cols], factor)

######################################
# FINAL CHECKS
######################################

dim(Arraez)
sum(is.na(Arraez))                         # should be 0; randomForest errors on NAs
sort(colSums(is.na(Arraez)), decreasing = TRUE)[1:5]
table(Arraez$DeltaPos)                     # check class balance
names(Arraez)[sapply(Arraez, is.character)]  # should be character(0)
sapply(Arraez[sapply(Arraez, is.factor)], nlevels)  # randomForest caps factors at 53 levels
setdiff(names(Arraez), keep_cols)          # should be character(0)
setdiff(keep_cols, names(Arraez))          # columns missing from the CSV
