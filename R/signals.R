#' Detect displayed colour signal in a reviewed ROI
#'
#' A saturation/value heuristic, not a velocity decoder or anatomical segmenter.
#' Exclude legends, annotations and colour boxes from the ROI. Monochrome
#' microvascular images require an independently supplied signal mask.
#' @param x An RGB `sono_image`.
#' @param roi Logical analysis ROI.
#' @param frame Frame number.
#' @param saturation Minimum HSV saturation in 0 to 1.
#' @param value Minimum HSV value in 0 to 1.
#' @return Logical signal mask, with threshold attributes.
#' @export
#' @examples
#' e <- sono_example("doppler")
#' m <- colour_signal(e$image, e$roi)
#' signal_fraction(m, e$roi)
colour_signal <- function(x, roi, frame = 1L, saturation = 0.3, value = 0.15) {
  .frame(x, frame); .mask(roi, dim(x$pixels)[1:2], "roi")
  .scalar(saturation, "saturation", 0, 1); .scalar(value, "value", 0, 1)
  if (dim(x$pixels)[4] != 3) .stop("Colour detection requires RGB; supply a reviewed mask for monochrome data.")
  z <- sono_frame(x, frame, FALSE)
  hi <- pmax(z[,,1], z[,,2], z[,,3]); lo <- pmin(z[,,1], z[,,2], z[,,3])
  sat <- ifelse(hi == 0, 0, (hi-lo)/hi)
  m <- roi & sat >= saturation & hi >= value & sat > 0
  attr(m, "thresholds") <- c(saturation=saturation, value=value)
  m
}

#' Calculate signal-area fraction with explicit denominators
#' @param signal Logical signal mask.
#' @param roi Logical analysis ROI of the same dimensions.
#' @param valid Optional logical valid-pixel mask. Invalid pixels are excluded
#'   from numerator and denominator; the excluded count is reported.
#' @return One-row data frame of counts and percent signal area.
#' @export
#' @examples
#' e <- sono_example("doppler")
#' signal_fraction(e$signal, e$roi)
signal_fraction <- function(signal, roi, valid = NULL) {
  if (length(dim(roi)) != 2) .stop("roi must be a matrix.")
  .mask(roi, dim(roi), "roi"); .mask(signal, dim(roi), "signal", FALSE)
  if (is.null(valid)) valid <- matrix(TRUE, nrow(roi), ncol(roi))
  .mask(valid, dim(roi), "valid", FALSE)
  use <- roi & valid
  if (!any(use)) .stop("No valid ROI pixels remain.")
  n <- sum(use); s <- sum(signal & use)
  data.frame(roi_pixels=sum(roi), valid_pixels=n, excluded_pixels=sum(roi & !valid),
             signal_pixels=s, percent=100*s/n)
}

#' Summarise a measured Doppler velocity waveform
#' @param time_s Strictly increasing sample times in seconds.
#' @param velocity_cm_s Measured velocities in cm/s; signed values allowed.
#' @param end_diastolic_cm_s Explicit end-diastolic velocity. No phase is guessed.
#' @return Peak systolic velocity (maximum), end-diastolic velocity, time-weighted
#'   mean, resistive index and pulsatility index. Nonpositive denominators fail.
#' @export
#' @examples
#' doppler_indices(c(0,0.2,0.5,1), c(20,60,30,20), 20)
doppler_indices <- function(time_s, velocity_cm_s, end_diastolic_cm_s) {
  .numbers(time_s,"time_s"); .numbers(velocity_cm_s,"velocity_cm_s",length(time_s))
  .scalar(end_diastolic_cm_s,"end_diastolic_cm_s")
  if (length(time_s)<2 || any(diff(time_s)<=0)) .stop("Need at least two increasing times.")
  peak <- max(velocity_cm_s)
  avg <- sum(diff(time_s)*(utils::head(velocity_cm_s,-1)+utils::tail(velocity_cm_s,-1))/2)/diff(range(time_s))
  if (peak<=0 || avg<=0) .stop("RI/PI require positive peak and mean velocity in the chosen direction.")
  if (end_diastolic_cm_s > peak) .stop("End-diastolic velocity exceeds the sampled peak.")
  data.frame(psv_cm_s=peak, edv_cm_s=end_diastolic_cm_s, mean_cm_s=avg,
             ri=(peak-end_diastolic_cm_s)/peak, pi=(peak-end_diastolic_cm_s)/avg)
}

#' Extract a timed ROI display-intensity curve
#' @param x A timed `sono_image`.
#' @param roi Logical ROI matrix, held fixed over the cine.
#' @return Data frame with frame, time_s, mean intensity, sd and n_pixels.
#' @export
#' @examples
#' e <- sono_example("cine")
#' utils::head(time_intensity(e$image, e$roi))
time_intensity <- function(x, roi) {
  .image(x); .mask(roi, dim(x$pixels)[1:2], "roi")
  if (is.null(x$times_s)) .stop("Recorded frame times are required.")
  ans <- lapply(seq_len(dim(x$pixels)[3]), function(f) {
    v <- sono_frame(x,f)[roi]
    data.frame(frame=f,time_s=x$times_s[f],intensity=mean(v),sd=stats::sd(v),n_pixels=length(v))
  })
  do.call(rbind,ans)
}

#' Describe enhancement in a time-intensity curve
#' @param time_s Strictly increasing times in seconds.
#' @param intensity Finite display intensities.
#' @param baseline Frames used to estimate baseline, before or at the peak.
#' @return Baseline, peak enhancement, time to peak relative to first sample,
#'   and signed baseline-subtracted trapezoidal area. These are display-signal
#'   summaries, not calibrated tissue perfusion.
#' @export
#' @examples
#' enhancement_summary(0:5, c(0.1,0.1,0.3,0.5,0.4,0.2), 1:2)
enhancement_summary <- function(time_s,intensity,baseline=1L) {
  .numbers(time_s,"time_s"); .numbers(intensity,"intensity",length(time_s))
  if(length(time_s)<2 || any(diff(time_s)<=0)) .stop("Need at least two increasing times.")
  .numbers(baseline,"baseline")
  if(any(baseline!=floor(baseline)) || any(baseline<1 | baseline>length(time_s)) || anyDuplicated(baseline))
    .stop("Invalid baseline indices.")
  base <- mean(intensity[baseline]); v <- intensity-base; peak <- which.max(v)
  if(any(baseline>peak)) .stop("Baseline indices extend beyond the peak.")
  data.frame(baseline=base, peak_enhancement=v[peak], time_to_peak_s=time_s[peak]-time_s[1],
             auc_intensity_s=sum(diff(time_s)*(utils::head(v,-1)+utils::tail(v,-1))/2))
}

#' Extract an M-mode display along one cine column
#' @param x A timed `sono_image`.
#' @param column One-based column within the image.
#' @return A list with depth-by-time intensity, time_s, and depth_mm (NULL
#'   without calibration). Depth is relative to the first calibrated row, not
#'   an absolute distance from the probe. This reslices cine, not native M-mode.
#' @export
#' @examples
#' e <- sono_example("cine")
#' dim(cine_mmode(e$image, 40)$intensity)
cine_mmode <- function(x,column) {
  .image(x); .scalar(column,"column",1,dim(x$pixels)[2],TRUE)
  if(is.null(x$times_s)) .stop("Recorded frame times are required.")
  z <- vapply(seq_len(dim(x$pixels)[3]),function(f) sono_frame(x,f)[,column],numeric(dim(x$pixels)[1]))
  depth <- NULL
  rows <- seq_len(nrow(z))
  if(!is.null(x$spacing_mm)) {
    if(column<x$bounds[1] || column>x$bounds[3]) .stop("Column outside calibrated region.")
    rows <- x$bounds[2]:x$bounds[4]
    depth <- (rows-x$bounds[2])*x$spacing_mm[2]
  }
  list(intensity=z[rows,,drop=FALSE],time_s=x$times_s,depth_mm=depth,rows=rows)
}
