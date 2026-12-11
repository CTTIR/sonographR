#' Aggregate technical repeats before participant-level analysis
#' @param data Data frame with subject_id, stage, mode and value.
#' @return A data frame with one row per subject/stage/mode and n_repeats,
#'   mean, sd. Missing values are rejected rather than silently dropped.
#' @export
#' @examples
#' head(aggregate_repeats(sono_example("study")))
aggregate_repeats <- function(data) {
  keys <- c("subject_id","stage","mode")
  if(!is.data.frame(data) || !all(c(keys,"value") %in% names(data)) || !nrow(data))
    .stop("data needs subject_id, stage, mode and value rows.")
  for(k in keys) .text(as.character(data[[k]]),k)
  .numbers(data$value,"value")
  groups <- interaction(lapply(data[keys], function(z) match(z, unique(z))),
                        drop=TRUE, lex.order=TRUE)
  out <- lapply(split(seq_len(nrow(data)),groups),function(i) {
    z <- data[i[1],keys,drop=FALSE]
    z$n_repeats <- length(i); z$mean <- mean(data$value[i]); z$sd <- stats::sd(data$value[i]); z
  })
  out <- do.call(rbind,out); rownames(out)<-NULL; out
}

#' Paired baseline changes with explicit zero-baseline handling
#' @param subject_id Unique subject identifiers, one per pair.
#' @param baseline,followup Numeric paired values.
#' @return Per-subject absolute change, fold change and percent change; ratios
#'   are NA for zero baseline, with a reason column. No group-ratio substitution.
#' @export
#' @examples
#' paired_change(c("A","B"), c(0,2), c(1,3))
paired_change <- function(subject_id,baseline,followup) {
  .text(subject_id,"subject_id"); .numbers(baseline,"baseline",length(subject_id))
  .numbers(followup,"followup",length(subject_id))
  if(anyDuplicated(subject_id)) .stop("One paired observation per subject is required.")
  ok <- baseline!=0
  fold <- pct <- rep(NA_real_,length(baseline))
  fold[ok] <- followup[ok]/baseline[ok]; pct[ok]<-100*(fold[ok]-1)
  data.frame(subject_id,baseline,followup,absolute_change=followup-baseline,
             fold_change=fold,percent_change=pct,reason=ifelse(ok,"defined","zero_baseline"))
}

#' Bland-Altman agreement for independent paired measurements
#' @param reference,measurement Paired finite numeric vectors.
#' @param subject_id Unique subject IDs; repeats must be aggregated first.
#' @return Bias and approximate 95 percent limits of agreement using 1.96 SD,
#'   plus paired mean/difference observations. These limits are descriptive,
#'   not confidence intervals and assume an approximately constant error spread.
#' @export
#' @examples
#' agreement_summary(1:5, c(1.1,2.2,2.9,4.1,5.2), letters[1:5])
agreement_summary <- function(reference,measurement,subject_id) {
  .numbers(reference,"reference"); .numbers(measurement,"measurement",length(reference))
  .text(subject_id,"subject_id")
  if(length(subject_id)!=length(reference) || anyDuplicated(subject_id) || length(reference)<3)
    .stop("Need at least three independent subject pairs.")
  d <- measurement-reference; bias<-mean(d); sd<-stats::sd(d)
  list(summary=data.frame(n_subjects=length(d),bias=bias,sd_difference=sd,
                          lower_loa=bias-1.96*sd,upper_loa=bias+1.96*sd),
       pairs=data.frame(subject_id,mean=(measurement+reference)/2,difference=d))
}

#' Make deterministic folds without splitting subjects
#' @param subject_id Subject identifiers, possibly repeated.
#' @param k Number of folds, between 2 and the number of subjects.
#' @param seed Random seed; the caller's random state is restored.
#' @return Integer fold assignment for every input row.
#' @export
#' @examples
#' grouped_folds(rep(letters[1:8], each=3), k=4)
grouped_folds <- function(subject_id,k=5L,seed=1L) {
  .text(subject_id,"subject_id"); ids<-sort(unique(subject_id))
  .scalar(k,"k",2,length(ids),TRUE)
  allocation <- .seed(seed,sample(rep(seq_len(k),length.out=length(ids))))
  unname(allocation[match(subject_id,ids)])
}

#' ROC curve with an explicit positive-score direction
#' @param truth Binary 0/1 outcomes.
#' @param score Finite numeric scores; larger means more positive.
#' @return List with rank-based AUC, ROC curve, and class denominators. No
#'   threshold is optimised or labelled clinically valid.
#' @export
#' @examples
#' roc_summary(c(0,0,1,1), c(0.1,0.4,0.4,0.9))
roc_summary <- function(truth,score) {
  .numbers(truth,"truth"); .numbers(score,"score",length(truth))
  if(any(!truth %in% c(0,1)) || length(unique(truth))!=2) .stop("truth must include both 0 and 1.")
  n1<-sum(truth==1);n0<-sum(truth==0)
  auc<-(sum(rank(score,ties.method="average")[truth==1])-n1*(n1+1)/2)/(n1*n0)
  thresholds<-c(Inf,sort(unique(score),decreasing=TRUE),-Inf)
  curve<-do.call(rbind,lapply(thresholds,function(t) data.frame(threshold=t,
    sensitivity=sum(score>=t & truth==1)/n1,specificity=sum(score<t & truth==0)/n0)))
  list(auc=auc,n_positive=n1,n_negative=n0,curve=curve,direction="higher_is_positive")
}

#' Subject-grouped logistic baseline validation
#'
#' Each held-out prediction is produced by a model fitted only on other
#' subjects. This is a technical baseline, not a clinical diagnostic model.
#' Both classes must be represented in each training partition. Complete-case
#' input is required; preprocessing must be performed within training folds.
#' @param data Data frame with subject_id, outcome (0/1), and numeric predictors.
#' @param predictors Character vector of predictor column names.
#' @param k Number of subject folds.
#' @param seed Seed passed to `grouped_folds()`.
#' @return Held-out predictions, fold audits, overall ROC, and convergence flags.
#' @export
#' @examples
#' d <- sono_example("classification")
#' fit <- grouped_logistic_cv(d, "signal", k=4)
#' fit$roc$auc
grouped_logistic_cv <- function(data,predictors,k=5L,seed=1L) {
  .text(predictors,"predictors")
  if(anyDuplicated(predictors) || any(predictors %in% c("subject_id","outcome"))) .stop("Invalid predictor names.")
  if(!is.data.frame(data) || !all(c("subject_id","outcome",predictors) %in% names(data))) .stop("Missing model columns.")
  .text(data$subject_id,"subject_id"); .numbers(data$outcome,"outcome")
  if(any(!data$outcome %in% c(0,1))) .stop("outcome must be 0/1.")
  for(p in predictors) .numbers(data[[p]],p,nrow(data))
  fold<-grouped_folds(data$subject_id,k,seed);pred<-rep(NA_real_,nrow(data));audit<-vector("list",k)
  # Neutral internal names avoid formula injection and non-syntactic columns.
  modeldata<-data.frame(y=data$outcome,data[predictors],check.names=FALSE)
  names(modeldata)<-c("y",paste0("x",seq_along(predictors)))
  for(f in seq_len(k)) {
    train<-fold!=f;test<-!train
    if(length(unique(data$outcome[train]))!=2) .stop("Training fold lacks both classes; revise k or the cohort.")
    model<-stats::glm(y~.,data=modeldata[train,,drop=FALSE],family=stats::binomial())
    if(model$rank < length(stats::coef(model))) .stop("Rank-deficient training design.")
    pred[test]<-stats::predict(model,newdata=modeldata[test,,drop=FALSE],type="response")
    audit[[f]]<-data.frame(fold=f,train_subjects=length(unique(data$subject_id[train])),
      test_subjects=length(unique(data$subject_id[test])),train_rows=sum(train),test_rows=sum(test),
      overlap=length(intersect(data$subject_id[train],data$subject_id[test])),converged=isTRUE(model$converged))
  }
  list(predictions=data.frame(subject_id=data$subject_id,outcome=data$outcome,fold=fold,score=pred),
       folds=do.call(rbind,audit),roc=roc_summary(data$outcome,pred),
       note="Observation-level ROC of held-out predictions; repeated rows are not independent subjects.")
}
