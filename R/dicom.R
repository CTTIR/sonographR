#' Read DICOM ultrasound with regional calibration
#'
#' Decoding is delegated to dicomr. Spatial regions use DICOM units code 3
#' (centimetres). No spacing is inferred from screen scale bars. Multiple
#' spatial regions require explicit selection. Cine frames remain temporal.
#' Unsupported codecs fail with the decoder's error.
#' @param file A DICOM filename.
#' @param region Optional region number from `ultrasound_regions()`.
#' @param frames Optional increasing, unique one-based source frame numbers.
#' @param max_samples Maximum decoded sample count, including RGB channels.
#' @param allow_display_timing Explicitly permit CineRate or
#'   RecommendedDisplayFrameRate as playback timing when acquisition timing is
#'   absent. Defaults to FALSE; the chosen source is recorded in provenance.
#' @return A `sono_image`; `ultrasound_regions()` returns a data frame.
#' @export
#' @examples
#' f <- system.file("extdata", "synthetic-us.dcm", package = "sonographR")
#' x <- read_ultrasound(f)
#' x
read_ultrasound <- function(file, region = NULL, frames = NULL,
                            max_samples = 5e7, allow_display_timing = FALSE) {
  .scalar(max_samples, "max_samples", 1)
  if(!is.logical(allow_display_timing) || length(allow_display_timing)!=1 || is.na(allow_display_timing))
    .stop("allow_display_timing must be TRUE or FALSE.")
  ds <- dicomr::read_dicom(file, stop_before_pixels = TRUE)
  if (!identical(as.character(ds$Modality), "US")) .stop("Expected Modality US.")
  if(identical(as.character(ds$SOPClassUID),"1.2.840.10008.5.1.4.1.1.6.2") ||
     !is.null(ds$NumberOfSlices)) .stop("Spatial volume encoding: use a reviewed volume adapter, such as read_artemis_volume().")
  info <- dicomr::dcm_pixel_info(ds)
  nf <- info$frames
  if (is.null(frames)) frames <- seq_len(nf)
  .numbers(frames, "frames")
  if (any(frames != floor(frames)) || any(frames < 1 | frames > nf) ||
      any(diff(frames) <= 0)) .stop("frames must be increasing unique source indices.")
  if (prod(c(info$rows, info$columns, length(frames), info$samples_per_pixel)) > max_samples)
    .stop("Decoded image exceeds max_samples; select fewer frames.")
  if (!info$photometric_interpretation %in%
      c("MONOCHROME1", "MONOCHROME2", "RGB", "YBR_FULL", "YBR_FULL_422"))
    .stop("Unsupported photometric interpretation.")
  if (info$pixel_representation != 0 || info$bits_stored < 1 || info$bits_stored > 16)
    .stop("Only unsigned 1-16 bit ultrasound display pixels are supported.")
  regs <- dicomr::dcm_us_regions(ds)
  spatial <- if (all(c("units_x", "units_y", "spatial_format") %in% names(regs)))
    which(regs$units_x == 3 & regs$units_y == 3 & regs$spatial_format == 1) else integer()
  if (is.null(region) && length(spatial) > 1)
    .stop("Multiple spatial regions: inspect ultrasound_regions() and select region.")
  if (is.null(region) && length(spatial) == 1) region <- spatial
  spacing <- calibration <- bounds <- NULL
  if (!is.null(region)) {
    .scalar(region, "region", 1, nrow(regs), TRUE)
    if (!region %in% spatial) .stop("Selected region is not calibrated 2D spatial data.")
    rr <- regs[region, ]
    spacing <- 10 * abs(c(rr$delta_x, rr$delta_y))
    .numbers(spacing, "DICOM region spacing", 2, TRUE)
    bounds <- c(rr$x0, rr$y0, rr$x1, rr$y1) + 1
    calibration <- paste("DICOM ultrasound region", region)
  }
  times<-NULL;timing_source<-"unknown"
  if(!is.null(ds$FrameTimeVector)) {
    ftv<-as.numeric(ds$FrameTimeVector);.numbers(ftv,"FrameTimeVector",nf)
    if(ftv[1]!=0 || any(ftv[-1]<=0)) .stop("Invalid FrameTimeVector increments.")
    times<-cumsum(ftv)/1000;timing_source<-"FrameTimeVector"
  } else if(!is.null(ds$FrameTime)) {
    ft<-as.numeric(ds$FrameTime);.scalar(ft,"FrameTime",.Machine$double.eps)
    times<-(seq_len(nf)-1)*ft/1000;timing_source<-"FrameTime"
  } else if(allow_display_timing) {
    rate<-ds$CineRate;timing_source<-"CineRate (playback assumption)"
    if(is.null(rate)) {rate<-ds$RecommendedDisplayFrameRate;timing_source<-"RecommendedDisplayFrameRate"}
    if(!is.null(rate)) {
      .scalar(as.numeric(rate),"display rate",.Machine$double.eps)
      times<-(seq_len(nf)-1)/as.numeric(rate)
    } else timing_source<-"unknown"
  }
  if(!is.null(times)) times<-times[frames]
  ds <- dicomr::read_dicom(file)
  raw <- dicomr::dcm_pixel_array(ds, frames = frames)
  # dicomr removes singleton frame/channel axes, so restore its documented order.
  dim(raw) <- c(length(frames), info$rows, info$columns, info$samples_per_pixel)
  pixels <- aperm(raw, c(2, 3, 1, 4)) / (2^info$bits_stored - 1)
  if (info$photometric_interpretation == "MONOCHROME1") pixels <- 1 - pixels
  out <- sono_image(pixels, spacing, times, calibration, bounds,
    list(sha256 = digest::digest(file = file, algo = "sha256"),
         frames = frames, source_frames = nf,
         transfer_syntax = info$transfer_syntax,
         photometric_interpretation = info$photometric_interpretation,
         decoder = paste("dicomr", utils::packageVersion("dicomr")),
         semantics = if(is.null(times)) "frames; timing unknown" else "timed frames",
         timing_source=timing_source, intensity = "stored display values scaled by bit depth"))
  out$regions <- regs
  out
}

#' @rdname read_ultrasound
#' @export
ultrasound_regions <- function(file) {
  dicomr::dcm_us_regions(dicomr::read_dicom(file, stop_before_pixels = TRUE))
}

#' Audit DICOM disclosure risks without returning identifier values
#'
#' This is an inspection aid, not de-identification or a privacy certificate.
#' Burned-in labels, private tags and visual inspection require separate review.
#' @param file A DICOM filename.
#' @return A data frame with risk category, presence and required review.
#' @export
#' @examples
#' dicom_privacy_audit(system.file("extdata", "synthetic-us.dcm", package="sonographR"))
dicom_privacy_audit <- function(file) {
  ds <- dicomr::read_dicom(file, stop_before_pixels = TRUE)
  tab <- as.data.frame(ds)
  sensitive <- c("PatientName", "PatientID", "PatientBirthDate", "AccessionNumber",
                 "InstitutionName", "ReferringPhysicianName", "StudyDate")
  present <- vapply(sensitive, function(k) any(tab$keyword == k & nzchar(tab$value)), logical(1))
  group <- suppressWarnings(strtoi(substr(gsub("[^0-9A-Fa-f]", "", tab$tag), 1, 4), 16L))
  data.frame(risk = c(sensitive, "PrivateElements", "BurnedInAnnotation", "VisualReview"),
             present = c(present, any(group %% 2 == 1, na.rm = TRUE),
                         !identical(ds$BurnedInAnnotation, "NO"), TRUE),
             action = c(rep("Review before sharing", length(sensitive)),
                        "Review nested private metadata", "Inspect pixels", "Inspect every exported frame"),
             row.names = NULL)
}

#' Convert a spectral Doppler pixel trace to physical coordinates
#' @param region One row of `ultrasound_regions()` with seconds and cm/s units.
#' @param xy Two-column matrix of one-based x,y pixel coordinates.
#' @return Data frame with time_s and velocity_cm_s. Signed deltas are preserved.
#' @export
#' @examples
#' r <- data.frame(units_x=4, units_y=7, delta_x=0.01, delta_y=-2,
#'   ref_pixel_x0=0, ref_pixel_y0=30, ref_physical_x=0, ref_physical_y=0,
#'   x0=0, x1=99, y0=0, y1=60)
#' spectral_coordinates(r, rbind(c(1, 31), c(11, 21)))
spectral_coordinates <- function(region, xy) {
  req <- c("units_x", "units_y", "delta_x", "delta_y", "ref_pixel_x0", "ref_pixel_y0",
           "ref_physical_x", "ref_physical_y", "x0", "x1", "y0", "y1")
  if (!is.data.frame(region) || nrow(region) != 1 || !all(req %in% names(region)))
    .stop("region must be one complete calibration row.")
  .numbers(unlist(region[req]), "region")
  if (region$units_x != 4 || region$units_y != 7 ||
      region$delta_x == 0 || region$delta_y == 0)
    .stop("Expected spectral units seconds and cm/s with nonzero deltas.")
  if (!is.matrix(xy) || ncol(xy) != 2 || !nrow(xy)) .stop("xy must have two columns.")
  .numbers(xy, "xy")
  p <- xy - 1
  if (any(p[, 1] < region$x0 | p[, 1] > region$x1 |
          p[, 2] < region$y0 | p[, 2] > region$y1)) .stop("Trace lies outside the region.")
  data.frame(time_s = region$ref_physical_x +
               (p[, 1] - region$ref_pixel_x0) * region$delta_x,
             velocity_cm_s = region$ref_physical_y +
               (p[, 2] - region$ref_pixel_y0) * region$delta_y)
}
