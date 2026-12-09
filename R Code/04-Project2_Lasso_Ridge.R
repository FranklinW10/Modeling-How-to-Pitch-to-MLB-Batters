source("Project2/Project2RF.R") 
library(glmnet)

RNGkind(sample.kind = "default")

set.seed(2291352)

#Run data cleaning and then project RF before this

# Use the same split as we did for RF
#train.idx <-sample(x = 1:nrow(Arraez), size=.8*nrow(Arraez))
#train.df <-Arraez[train.idx,]  
#test.df <-Arraez[-train.idx,]  

dim(train.df) ; dim(test.df)
lr_mle <- glm(DeltaPos ~.,
              data=train.df, #using train
              family = binomial(link="logit")) #our response is binary

#still lets look at the coeffictions
lr_ml_coefs <- coef(lr_mle)
lr_ml_coefs
Arraez$DeltaPos = ifelse(Arraez$DeltaPos == "1",1,0) #binary-ize popular

x.train <- model.matrix(DeltaPos ~., data=train.df)[,-1]
x.test <- model.matrix(DeltaPos ~., data=test.df)[,-1]

y.train <- as.numeric(as.character(train.df$DeltaPos))   # 0/1 numeric
y.test  <- as.numeric(as.character(test.df$DeltaPos))

#now we can use cross validation to estimate our ridge and lasso models
lr_lasso_cv <- cv.glmnet(x.train, #training matrix
                         y.train, #y vector 
                         family=binomial(link = "logit"),
                         alpha = 1 ) #this fita a lasso

lr_ridge_cv <- cv.glmnet(x.train, #training matrix
                         y.train, #y vector 
                         family=binomial(link = "logit"),
                         alpha = 0) #this fits a ridge

plot(lr_lasso_cv, sign.lambda=1)

plot(lr_ridge_cv, sign.lambda=1)
best_lasso_lambda <- lr_lasso_cv$lambda.min
best_ridge_lambda <- lr_ridge_cv$lambda.min


final_lasso <- glmnet(x.train, #training matrix
                      y.train, #y vector 
                      family=binomial(link = "logit"),
                      alpha = 1, #this fits a lasso
                      lambda=best_lasso_lambda) 

final_ridge <- glmnet(x.train, #training matrix
                      y.train, #y vector 
                      family=binomial(link = "logit"),
                      alpha = 0,#this fits a ridge
                      lambda=best_ridge_lambda) 

test.df.preds <- test.df %>%
  mutate(mle_pred =predict(lr_mle, test.df, type = "response"),
         lasso_pred=predict(final_lasso, x.test, type = "response")[,1],
         ridge_pred=predict(final_ridge, x.test, type = "response")[,1],
         
  )



mle_rocCurve <- roc(response= as.factor(test.df.preds$DeltaPos),
                    predictor = test.df.preds$mle_pred,
                    levels = c("0","1"))


lasso_rocCurve <- roc(response= as.factor(test.df.preds$DeltaPos),
                      predictor = test.df.preds$lasso_pred,
                      levels = c("0","1"))



ridge_rocCurve <- roc(response= as.factor(test.df.preds$DeltaPos),
                      predictor = test.df.preds$ridge_pred,
                      levels = c("0","1"))

mle_data <- data.frame(
  Model = "MLE",
  Specificity = mle_rocCurve$specificities,
  Sensitivity = mle_rocCurve$sensitivities,
  AUC = as.numeric(mle_rocCurve$auc)
)
#make data frame of lasso ROC info
lasso_data <- data.frame(
  Model = "Lasso",
  Specificity = lasso_rocCurve$specificities,
  Sensitivity = lasso_rocCurve$sensitivities,
  AUC = lasso_rocCurve$auc %>% as.numeric
)
#make data frame of ridge ROC info
ridge_data <- data.frame(
  Model = "Ridge",
  Specificity = ridge_rocCurve$specificities,
  Sensitivity = ridge_rocCurve$sensitivities,
  AUC = ridge_rocCurve$auc%>% as.numeric
)

# Combine all the data frames
roc_data <- rbind(mle_data, lasso_data, ridge_data)

ggplot() +
  geom_line(aes(x = 1 - Specificity, y = Sensitivity, color = Model),data = roc_data) +
  geom_text(data = roc_data %>% group_by(Model) %>% slice(1), 
            aes(x = 0.75, y = c(0.75, 0.65, 0.55), colour = Model,
                label = paste0(Model, " AUC = ", round(AUC, 3)))) +
  scale_colour_brewer(palette = "Paired") +
  labs(x = "1 - Specificity", y = "Sensitivity", color = "Model") +
  theme_minimal()


# Lasso AUC = .834
# MLE AUC = .833
# Ridge AUC = .833

##############################################################################################


# DESIGN MATRIX WITH zone:strikes interaction term, built once from train + test

all.df  <- rbind(train.df, test.df)
x_all   <- model.matrix(DeltaPos ~ . + zone:strikes, data = all.df)[, -1]
x.train2 <- x_all[1:nrow(train.df), ]
x.test2  <- x_all[(nrow(train.df) + 1):nrow(all.df), ]

y.train2 <- as.numeric(as.character(train.df$DeltaPos))   # numeric 0/1 for binomial(link = "logit")

set.seed(2291352)
lr_lasso_int_cv <- cv.glmnet(x.train2, 
                             y.train2,
                             family = binomial(link = "logit"), alpha = 1)
set.seed(2291352)
lr_ridge_int_cv <- cv.glmnet(x.train2, y.train2,
                             family = binomial(link = "logit"), alpha = 0)

plot(lr_lasso_int_cv, sign.lambda=1)

plot(lr_ridge_int_cv, sign.lambda=1)
best_lasso_int_lambda <- lr_lasso_int_cv$lambda.min
best_ridge_int_lambda <- lr_ridge_int_cv$lambda.min

lr_mle_int <- glm(DeltaPos ~ . + zone:strikes,
                  data = train.df,
                  family = binomial(link = "logit"))

final_int_lasso <- glmnet(x.train2, #training matrix
                      y.train2, #y vector 
                      family=binomial(link = "logit"),
                      alpha = 1, #this fits a lasso
                      lambda=best_lasso_int_lambda ) 

final_int_ridge <- glmnet(x.train2, #training matrix
                      y.train2, #y vector 
                      family=binomial(link = "logit"),
                      alpha = 0,#this fits a ridge
                      lambda=best_ridge_int_lambda) 

test.df.preds.int <- test.df %>%
  mutate(mle_int_pred = predict(lr_mle_int, newdata = test.df, type = "response"),
    lasso_int_pred = predict(final_int_lasso, x.test2, type = "response")[, 1],
      ridge_int_pred = predict(final_int_ridge, x.test2, type = "response")[, 1])


mle_int_rocCurve <- roc(response  = as.factor(test.df.preds.int$DeltaPos),
                        predictor = test.df.preds.int$mle_int_pred,
                        levels    = c("0", "1"))

lasso_int_rocCurve <- roc(response  = as.factor(test.df.preds.int$DeltaPos),
                          predictor = test.df.preds.int$lasso_int_pred,
                          levels    = c("0", "1"))

ridge_int_rocCurve <- roc(response  = as.factor(test.df.preds.int$DeltaPos),
                          predictor = test.df.preds.int$ridge_int_pred,
                          levels    = c("0", "1"))

# Data frames for plotting
mle_int_data <- data.frame(
  Model       = "MLE + interaction",
  Specificity = mle_int_rocCurve$specificities,
  Sensitivity = mle_int_rocCurve$sensitivities,
  AUC         = as.numeric(mle_int_rocCurve$auc)
)

lasso_int_data <- data.frame(
  Model       = "Lasso + interaction",
  Specificity = lasso_int_rocCurve$specificities,
  Sensitivity = lasso_int_rocCurve$sensitivities,
  AUC         = as.numeric(lasso_int_rocCurve$auc)
)

ridge_int_data <- data.frame(
  Model       = "Ridge + interaction",
  Specificity = ridge_int_rocCurve$specificities,
  Sensitivity = ridge_int_rocCurve$sensitivities,
  AUC         = as.numeric(ridge_int_rocCurve$auc)
)

# Combine
roc_int_data <- rbind(mle_int_data, lasso_int_data, ridge_int_data)

# Plot
ggplot() +
  geom_line(aes(x = 1 - Specificity, y = Sensitivity, color = Model),
            data = roc_int_data) +
  geom_text(data = roc_int_data %>% group_by(Model) %>% slice(1),
            aes(x = 0.70, y = c(0.75, 0.65, 0.55), colour = Model,
                label = paste0(Model, " AUC = ", round(AUC, 3)))) +
  scale_colour_brewer(palette = "Paired") +
  labs(x = "1 - Specificity", y = "Sensitivity", color = "Model") +
  theme_minimal()


#LASSO + interaction test AUC: 0.855 
#RIDGE + interaction test AUC: 0.849
#MLE + interaction test AUC: 0.853

#############################################################
#Examining coefficients 
#############################################################

# Non-interaction lasso (lambda.min): nonzero terms, largest first
lasso_coefs <- coef(final_lasso)
lasso_df <- data.frame(term = rownames(lasso_coefs),
                       coef = as.numeric(lasso_coefs)) %>%
  filter(term != "(Intercept)", coef != 0) %>%
  arrange(desc(abs(coef)))
lasso_df
nrow(lasso_df)   # terms kept, out of ncol(x.train)
ncol(x.train)

# Interaction lasso (lambda.min)
lasso_int_coefs <- coef(final_int_lasso)
lasso_int_df <- data.frame(term = rownames(lasso_int_coefs),
                           coef = as.numeric(lasso_int_coefs)) %>%
  filter(term != "(Intercept)", coef != 0) %>%
  arrange(desc(abs(coef)))
lasso_int_df
nrow(lasso_int_df)
ncol(x.train2)

# Which terms did the interaction add or drop?
setdiff(lasso_int_df$term, lasso_df$term)

