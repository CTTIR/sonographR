#' Construct an ultrasound region-of-interest mask
#' @param dims Image dimensions c(rows,columns).
#' @param bounds Rectangle c(xmin,ymin,xmax,ymax), inclusive pixel centres.
#' @param vertices Polygon matrix with columns x,y in pixel coordinates.
#' @return A logical matrix. Polygon boundary pixel centres are included.
#' @export
#' @examples
#' roi_rectangle(c(20, 30), c(5, 5, 15, 15))
roi_rectangle <- function(dims, bounds) {
  .numbers(dims, "dims", 2, TRUE)
  .numbers(bounds, "bounds", 4)
  if (any(dims != floor(dims)) || prod(dims) > 5e7) .stop("Invalid or oversized dims.")
  if (any(bounds != floor(bounds)) || bounds[1] < 1 || bounds[2] < 1 ||
      bounds[3] > dims[2] || bounds[4] > dims[1] ||
      bounds[1] > bounds[3] || bounds[2] > bounds[4]) .stop("Invalid rectangle bounds.")
  m <- matrix(FALSE, dims[1], dims[2])
  m[bounds[2]:bounds[4], bounds[1]:bounds[3]] <- TRUE
  m
}

#' @rdname roi_rectangle
#' @export
roi_polygon <- function(dims, vertices) {
  .numbers(dims, "dims", 2, TRUE)
  if (any(dims != floor(dims)) || prod(dims) > 5e7) .stop("Invalid or oversized dims.")
  if (!is.matrix(vertices) || ncol(vertices) != 2 || nrow(vertices) < 3)
    .stop("vertices must contain at least three x,y pairs.")
  .numbers(vertices, "vertices")
  if (any(vertices[, 1] < 1 | vertices[, 1] > dims[2] |
          vertices[, 2] < 1 | vertices[, 2] > dims[1])) .stop("Polygon outside image.")
  x <- rep(seq_len(dims[2]), each = dims[1])
  y <- rep(seq_len(dims[1]), dims[2])
  inside <- boundary <- rep(FALSE, length(x))
  j <- nrow(vertices)
  for (i in seq_len(nrow(vertices))) {
    a <- vertices[i, ]; b <- vertices[j, ]
    cross <- (x - a[1]) * (b[2] - a[2]) - (y - a[2]) * (b[1] - a[1])
    boundary <- boundary | (abs(cross) < 1e-10 &
      x >= min(a[1], b[1]) & x <= max(a[1], b[1]) &
      y >= min(a[2], b[2]) & y <= max(a[2], b[2]))
    if (a[2] != b[2]) {
      hit <- (a[2] > y) != (b[2] > y)
      inside <- xor(inside, hit & x < (b[1]-a[1])*(y-a[2])/(b[2]-a[2])+a[1])
    }
    j <- i
  }
  matrix(inside | boundary, dims[1], dims[2])
}

#' Calibrated caliper distance and angle
#' @param x A calibrated `sono_image`.
#' @param from,to Numeric x,y pixel-centre coordinates, one based.
#' @param vertex Vertex of the angle.
#' @return Distance in mm, or angle in degrees in 0 to 180.
#' @export
#' @examples
#' x <- sono_example("doppler")$image
#' measure_distance(x, c(20,20), c(30,20))
measure_distance <- function(x, from, to) {
  .image(x); .numbers(from, "from", 2); .numbers(to, "to", 2)
  .within(x, rbind(from, to))
  sqrt(sum(((to - from) * x$spacing_mm)^2))
}

#' @rdname measure_distance
#' @export
measure_angle <- function(x, from, vertex, to) {
  .image(x); .numbers(from, "from", 2); .numbers(vertex, "vertex", 2); .numbers(to, "to", 2)
  .within(x, rbind(from, vertex, to))
  a <- (from - vertex) * x$spacing_mm; b <- (to - vertex) * x$spacing_mm
  den <- sqrt(sum(a*a) * sum(b*b))
  if (den == 0) .stop("Angle requires two nonzero arms.")
  acos(max(-1, min(1, sum(a*b)/den))) * 180/pi
}

#' Measure an ultrasound ROI
#' @param x A `sono_image`.
#' @param mask Logical ROI matrix.
#' @param frame One-based frame number.
#' @return One-row data frame with pixel count, area_mm2 (NA if uncalibrated),
#'   mean, standard deviation, median and interquartile range of display intensity.
#' @export
#' @examples
#' e <- sono_example("doppler")
#' roi_metrics(e$image, e$roi)
roi_metrics <- function(x, mask, frame = 1L) {
  .frame(x, frame); .mask(mask, dim(x$pixels)[1:2])
  area <- NA_real_
  if (!is.null(x$spacing_mm)) {
    .mask_within(x, mask)
    area <- sum(mask) * prod(x$spacing_mm)
  }
  v <- sono_frame(x, frame)[mask]
  data.frame(n_pixels = length(v), area_mm2 = area, mean = mean(v),
             sd = stats::sd(v), median = stats::median(v), iqr = stats::IQR(v))
}

#' Compare binary annotations
#' @param reference,prediction Logical matrices of identical dimensions.
#' @return Pixel counts, Dice, Jaccard, sensitivity and precision. Undefined
#'   denominators return NA, including overlap of two empty masks.
#' @export
#' @examples
#' a <- roi_rectangle(c(10,10), c(2,2,6,6))
#' segmentation_overlap(a, a)
segmentation_overlap <- function(reference, prediction) {
  if (length(dim(reference)) != 2) .stop("reference must be a matrix.")
  .mask(reference, dim(reference), "reference", FALSE)
  .mask(prediction, dim(reference), "prediction", FALSE)
  tp <- sum(reference & prediction); fp <- sum(!reference & prediction)
  fn <- sum(reference & !prediction)
  divide <- function(a,b) if (b == 0) NA_real_ else a/b
  data.frame(tp=tp, fp=fp, fn=fn, dice=divide(2*tp,2*tp+fp+fn),
             jaccard=divide(tp,tp+fp+fn), sensitivity=divide(tp,tp+fn),
             precision=divide(tp,tp+fp))
}
