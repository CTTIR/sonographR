#' Construct a calibrated ultrasound image or cine
#'
#' @param pixels Numeric matrix or array in row, column, frame, channel order.
#'   A three-dimensional array is always grayscale cine. RGB requires four
#'   dimensions, with three channels. All values must be in 0 to 1.
#' @param spacing_mm Optional c(x,y) pixel spacing in millimetres.
#' @param times_s Optional strictly increasing frame times in seconds.
#' @param calibration Text describing the source of a manual calibration.
#' @param bounds Calibrated rectangle c(xmin,ymin,xmax,ymax), in one-based
#'   pixel-centre coordinates. Defaults to the entire image.
#' @param provenance A list of source and processing information.
#' @return A `sono_image` with pixels, calibration, timing and provenance.
#' @export
#' @examples
#' x <- sono_image(matrix(seq(0, 1, length.out = 100), 10), c(0.2, 0.3),
#'                 calibration = "Phantom calibration")
#' x
sono_image <- function(pixels, spacing_mm = NULL, times_s = NULL,
                       calibration = NULL, bounds = NULL, provenance = list()) {
  d <- dim(pixels)
  if (!is.numeric(pixels) || is.null(d) || !length(d) %in% 2:4 ||
      any(d < 1) || any(!is.finite(pixels)) || any(pixels < 0 | pixels > 1))
    .stop("pixels must be a finite matrix/array with values in [0,1].")
  if (length(d) == 2) d <- c(d, 1L, 1L)
  if (length(d) == 3) d <- c(d, 1L)
  if (!d[4] %in% c(1L, 3L)) .stop("Use one grayscale or three RGB channels.")
  dim(pixels) <- d
  if (!is.list(provenance)) .stop("provenance must be a list.")
  if (!is.null(spacing_mm)) {
    .numbers(spacing_mm, "spacing_mm", 2, TRUE)
    .text(calibration, "calibration")
    if (length(calibration) != 1) .stop("calibration must be one string.")
  }
  if (!is.null(times_s)) {
    .numbers(times_s, "times_s", d[3])
    if (any(diff(times_s) <= 0)) .stop("times_s must be strictly increasing.")
  }
  if (is.null(bounds)) bounds <- c(1, 1, d[2], d[1])
  .numbers(bounds, "bounds", 4)
  if (any(bounds != floor(bounds)) || bounds[1] < 1 || bounds[2] < 1 ||
      bounds[3] > d[2] || bounds[4] > d[1] ||
      bounds[3] < bounds[1] || bounds[4] < bounds[2])
    .stop("bounds must be an integer rectangle inside the image.")
  structure(list(pixels = pixels, spacing_mm = spacing_mm, times_s = times_s,
                 bounds = bounds, calibration = calibration,
                 regions = NULL, provenance = provenance), class = "sono_image")
}

#' @export
print.sono_image <- function(x, ...) {
  d <- dim(x$pixels)
  cat("Ultrasound:", d[1], "rows x", d[2], "columns x", d[3], "frames;",
      if (d[4] == 3) "RGB" else "grayscale", "\n")
  cat("Calibration:", if (is.null(x$spacing_mm)) "unknown" else
        paste(x$spacing_mm, collapse = " x "),
      if (!is.null(x$spacing_mm)) "mm/pixel" else "", "\n")
  cat("Timing:", if (is.null(x$times_s)) "unknown" else "recorded", "\n")
  invisible(x)
}

#' Extract one ultrasound frame
#' @param x A `sono_image`.
#' @param frame One-based frame number.
#' @param grayscale Convert RGB to display luminance using fixed weights.
#' @return A matrix for grayscale or a row/column/channel RGB array.
#' @export
#' @examples
#' dim(sono_frame(sono_example("doppler")$image))
sono_frame <- function(x, frame = 1L, grayscale = TRUE) {
  .frame(x, frame)
  if (!is.logical(grayscale) || length(grayscale) != 1 || is.na(grayscale))
    .stop("grayscale must be TRUE or FALSE.")
  d <- dim(x$pixels)
  if (d[4] == 1) return(matrix(x$pixels[, , frame, 1], d[1], d[2]))
  z <- array(x$pixels[, , frame, , drop = FALSE], c(d[1], d[2], 3))
  if (!grayscale) return(z)
  0.2126 * z[, , 1] + 0.7152 * z[, , 2] + 0.0722 * z[, , 3]
}

#' Crop an ultrasound image within its calibrated region
#' @param x A `sono_image`.
#' @param bounds Inclusive rectangle c(xmin,ymin,xmax,ymax) in the current image.
#' @return A `sono_image` with local pixel coordinates, unchanged spacing and
#'   timing, and a recorded source-coordinate offset. The source is not modified.
#'   Reconstruction poses must refer to the cropped first-pixel centre; compose
#'   the parent pose with the crop translation before reconstruction.
#' @export
#' @examples
#' e <- sono_example("doppler")
#' crop_ultrasound(e$image,c(12,24,68,54))
crop_ultrasound <- function(x,bounds) {
  .image(x)
  roi_rectangle(dim(x$pixels)[1:2],bounds)
  if(!is.null(x$spacing_mm)) .within(x,rbind(bounds[1:2],bounds[3:4]))
  p<-x$provenance
  offset<-p$crop_offset_xy
  if(is.null(offset)) offset<-c(0,0)
  p$crop_offset_xy<-offset+bounds[1:2]-1
  p$crop_bounds_in_parent<-bounds
  sono_image(x$pixels[bounds[2]:bounds[4],bounds[1]:bounds[3],,,drop=FALSE],
    x$spacing_mm,x$times_s,x$calibration,provenance=p)
}
