test_that("collection sheets are typed, round-trippable and never infer missing windows", {
  d<-acquisition_template();expect_equal(nrow(d),0);expect_silent(validate_acquisitions(d))
  f<-tempfile(fileext=".csv");paths<-write_acquisitions(d,f);on.exit(unlink(paths))
  expect_true(all(file.exists(paths)))
  expect_error(write_acquisitions(d,f),"exists")
  s<-efast_completeness(d,c("RUQ","LUQ"));expect_true(all(s$status=="missing"))
  row<-lapply(d,function(x) if(is.numeric(x)) NA_real_ else "recorded")
  row$acquisition_id<-"A1";row$subject_id<-"P1";row$visit_id<-"V1";row$side<-"right"
  row$mode<-"B";row$quality<-"adequate";row$finding<-"negative";row$source_sha256<-"";row$window<-"RUQ"
  d<-as.data.frame(row);expect_silent(validate_acquisitions(d))
  expect_equal(efast_completeness(d,c("RUQ","LUQ"))$status,c("negative_observed","missing"))
  d$quality<-"uninterpretable";expect_error(validate_acquisitions(d),"Uninterpretable")
  d$finding<-"indeterminate";expect_silent(validate_acquisitions(d))
  d$frequency_mhz<-0;expect_error(validate_acquisitions(d),"positive")
})

test_that("static plots render headlessly and restore graphics layout", {
  f<-tempfile(fileext=".pdf");grDevices::pdf(f);on.exit({grDevices::dev.off();unlink(f)})
  before<-graphics::par("mfrow")
  e<-sono_example("doppler");expect_silent(plot_sono(e$image,roi=e$roi))
  v<-sono_example("volume");expect_silent(plot_volume(v))
  expect_identical(graphics::par("mfrow"),before)
  expect_silent(plot_surface(surface_mesh(v,level=0.65)))
  expect_gt(file.info(f)$size,0)
})

test_that("catalogue and download guards are usable without a network", {
  expect_gte(nrow(ultrasound_datasets()),7)
  d<-ultrasound_downloads();expect_true(all(grepl("^[a-f0-9]{64}$",d$sha256)))
  expect_error(download_ultrasound("unknown",tempdir()),"Unknown")
  nc<-d$id[grepl("NC",d$license)][1]
  expect_error(download_ultrasound(nc,tempdir()),"noncommercial")
  f<-file.path(tempdir(),d$filename[1]);writeLines("different file",f);on.exit(unlink(f))
  expect_error(download_ultrasound(d$id[1],tempdir()),"different checksum")
  expect_equal(readLines(f),"different file")
})
