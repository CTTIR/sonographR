test_that("polygon and rectangle masks agree on pixel centres including boundary", {
  r<-roi_rectangle(c(10,12),c(2,3,7,9))
  p<-roi_polygon(c(10,12),rbind(c(2,3),c(7,3),c(7,9),c(2,9)))
  expect_identical(r,p)
  expect_identical(p,roi_polygon(c(10,12),rbind(c(2,9),c(7,9),c(7,3),c(2,3))))
  expect_error(roi_rectangle(c(3,4),c(1,1,5,2)),"Invalid")
  expect_error(roi_polygon(c(3,4),rbind(c(0,1),c(2,2),c(3,3))),"outside")
  overlap<-segmentation_overlap(r,p)
  expect_equal(overlap$dice,1)
  empty<-matrix(FALSE,10,12)
  expect_true(is.na(segmentation_overlap(empty,empty)$dice))
  expect_equal(segmentation_overlap(r,empty)$sensitivity,0)
})

test_that("colour signal fraction uses only valid ROI pixels", {
  e<-sono_example("doppler")
  m<-colour_signal(e$image,e$roi)
  expect_equal(unname(as.vector(m)),as.vector(e$signal),ignore_attr=TRUE)
  f<-signal_fraction(m,e$roi)
  expect_equal(f$percent,100*sum(e$signal)/sum(e$roi))
  outside<-m;outside[1,1]<-TRUE
  expect_equal(signal_fraction(outside,e$roi)$percent,f$percent)
  valid<-!e$signal
  f2<-signal_fraction(m,e$roi,valid)
  expect_equal(f2$percent,0)
  expect_equal(f2$excluded_pixels,sum(e$signal))
  expect_error(signal_fraction(m,e$roi,matrix(FALSE,64,80)),"No valid")
  expect_error(colour_signal(sono_example("cine")$image,e$roi),"RGB")
})

test_that("signed spectral calibration and measured waveform indices are explicit", {
  r<-data.frame(units_x=4,units_y=7,delta_x=0.01,delta_y=-2,
    ref_pixel_x0=0,ref_pixel_y0=30,ref_physical_x=0,ref_physical_y=0,x0=0,x1=99,y0=0,y1=60)
  z<-spectral_coordinates(r,rbind(c(1,31),c(11,21)))
  expect_equal(z$time_s,c(0,0.1));expect_equal(z$velocity_cm_s,c(0,20))
  expect_error(spectral_coordinates(r,rbind(c(101,1))),"outside")
  r$units_y<-3;expect_error(spectral_coordinates(r,rbind(c(1,1))),"spectral units")
  v<-doppler_indices(c(0,1,2),c(2,6,2),2)
  expect_equal(v$mean_cm_s,4);expect_equal(v$ri,2/3);expect_equal(v$pi,1)
  expect_error(doppler_indices(c(0,1),c(0,0),0),"positive")
  expect_error(doppler_indices(c(0,1),c(1,2),3),"exceeds")
})

test_that("time curves respect acquisition timing and exact trapezoidal area", {
  z<-array(rep(c(0,1,0),each=4),c(2,2,3))
  x<-sono_image(z,times_s=c(0,1,3))
  curve<-time_intensity(x,matrix(TRUE,2,2))
  expect_equal(curve$intensity,c(0,1,0));expect_equal(curve$time_s,c(0,1,3))
  e<-enhancement_summary(curve$time_s,curve$intensity)
  expect_equal(e$auc_intensity_s,1.5);expect_equal(e$time_to_peak_s,1)
  expect_equal(cine_mmode(x,1)$intensity,matrix(rep(c(0,1,0),each=2),2,3))
  expect_error(time_intensity(sono_image(z),matrix(TRUE,2,2)),"times")
  expect_error(enhancement_summary(0:2,c(0,1,0),3),"beyond")
})
