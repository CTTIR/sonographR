.stop <- function(...) stop(..., call. = FALSE)
.scalar <- function(x, name, lower = -Inf, upper = Inf, integer = FALSE) {
  if (!is.numeric(x) || length(x) != 1L || !is.finite(x) ||
      x < lower || x > upper || (integer && x != floor(x)))
    .stop(name, " must be a finite ", if (integer) "integer " else "number ",
          "between ", lower, " and ", upper, ".")
  invisible(x)
}
.numbers <- function(x, name, n = NULL, positive = FALSE) {
  if (!is.numeric(x) || !length(x) || any(!is.finite(x)) ||
      (!is.null(n) && length(x) != n) || (positive && any(x <= 0)))
    .stop(name, " must contain ", if (!is.null(n)) paste(n, " ") else "",
          "finite ", if (positive) "positive " else "", "numbers.")
  invisible(x)
}
.text <- function(x, name) {
  if (!is.character(x) || !length(x) || anyNA(x) || any(!nzchar(trimws(x))))
    .stop(name, " must contain non-empty text.")
  invisible(x)
}
.image <- function(x) {
  if (!inherits(x, "sono_image")) .stop("x must be a sono_image.")
  invisible(x)
}
.mask <- function(mask, dims, name = "mask", nonempty = TRUE) {
  if (!is.logical(mask) || !identical(dim(mask), as.integer(dims)) || anyNA(mask))
    .stop(name, " must be a logical matrix with the image dimensions and no NA.")
  if (nonempty && !any(mask)) .stop(name, " must contain at least one pixel.")
  invisible(mask)
}
.frame <- function(x, frame) {
  .image(x)
  .scalar(frame, "frame", 1, dim(x$pixels)[3], TRUE)
  invisible(frame)
}
.within <- function(x, xy) {
  if (is.null(x$spacing_mm)) .stop("Physical measurement requires calibration.")
  b <- x$bounds
  if (any(xy[, 1] < b[1] | xy[, 1] > b[3] |
          xy[, 2] < b[2] | xy[, 2] > b[4]))
    .stop("Measurement extends outside the calibrated region.")
  invisible(TRUE)
}
.mask_within <- function(x, mask) {
  ij <- which(mask, arr.ind = TRUE)
  .within(x, ij[, 2:1, drop = FALSE])
}
.seed <- function(seed, expr) {
  .scalar(seed, "seed", 0, .Machine$integer.max, TRUE)
  exists_seed <- exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  if (exists_seed) old <- get(".Random.seed", envir = .GlobalEnv)
  on.exit(if (exists_seed) assign(".Random.seed", old, envir = .GlobalEnv)
          else if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE))
            rm(".Random.seed", envir = .GlobalEnv))
  set.seed(seed)
  force(expr)
}
