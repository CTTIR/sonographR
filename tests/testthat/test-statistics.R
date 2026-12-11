test_that("repeat aggregation and paired ratios preserve the analysis unit", {
  d<-sono_example("study");a<-aggregate_repeats(d)
  expect_equal(nrow(a),18*3*2);expect_true(all(a$n_repeats==3))
  expect_equal(mean(a$mean),mean(d$value))
  p<-paired_change(c("A","B"),c(0,2),c(1,3))
  expect_equal(p$absolute_change,c(1,1));expect_equal(p$percent_change,c(NA,50))
  expect_equal(p$reason,c("zero_baseline","defined"))
  expect_error(paired_change(c("A","A"),1:2,2:3),"One paired")
  d$value[1]<-NA;expect_error(aggregate_repeats(d),"finite")
})

test_that("grouped folds never leak subjects and restore the random stream", {
  set.seed(123);old<-.Random.seed
  id<-rep(letters[1:12],each=4)
  fold<-grouped_folds(id,4,42)
  expect_identical(.Random.seed,old)
  expect_true(all(vapply(split(fold,id),function(x) length(unique(x))==1,logical(1))))
  expect_equal(as.numeric(table(fold)),rep(12,4))
  expect_identical(fold,grouped_folds(id,4,42))
  expect_error(grouped_folds(id,13),"k")
})

test_that("ROC is directed and handles ties with their rank probability", {
  expect_equal(roc_summary(c(0,0,1,1),c(1,2,3,4))$auc,1)
  expect_equal(roc_summary(c(0,0,1,1),c(4,3,2,1))$auc,0)
  expect_equal(roc_summary(c(0,0,1,1),rep(0,4))$auc,0.5)
  expect_equal(roc_summary(c(0,0,1,1),c(0.1,0.4,0.4,0.9))$auc,0.875)
  expect_error(roc_summary(c(1,1),c(1,2)),"both")
})

test_that("held-out predictions match an independently fitted training subset", {
  d<-sono_example("classification")
  cv<-grouped_logistic_cv(d,"signal",4,2)
  expect_true(all(cv$folds$overlap==0));expect_true(all(cv$folds$converged))
  test<-cv$predictions$fold==1
  ref<-glm(outcome~signal,data=d[!test,],family=binomial())
  expect_equal(cv$predictions$score[test],unname(predict(ref,d[test,],type="response")))
  expect_equal(nrow(cv$predictions),nrow(d))
  expect_error(grouped_logistic_cv(d,"outcome",4),"Invalid")
})

test_that("agreement requires independent subject pairs", {
  a<-agreement_summary(1:5,(1:5)+2,letters[1:5])
  expect_equal(a$summary$bias,2);expect_equal(a$summary$lower_loa,2)
  expect_equal(a$summary$upper_loa,2)
  expect_error(agreement_summary(1:5,1:5,rep("A",5)),"independent")
})


test_that("punctuation in grouping keys cannot merge distinct participants", {
  d <- data.frame(subject_id=c("a.b","a","a.b"),stage=c("c","b.c","c"),
                  mode="power",value=c(1,9,3))
  z <- aggregate_repeats(d)
  expect_equal(nrow(z),2)
  expect_equal(z$mean[z$subject_id=="a.b"],2)
  expect_equal(z$n_repeats[z$subject_id=="a"],1)
})
