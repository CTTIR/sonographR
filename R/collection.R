#' Ultrasound acquisition data dictionary and empty collection sheet
#' @return `acquisition_dictionary()` returns field, type and meaning.
#'   `acquisition_template()` returns a zero-row typed data frame.
#' @export
#' @examples
#' acquisition_dictionary()
#' acquisition_template()
acquisition_dictionary <- function() {
  data.frame(field=c("acquisition_id","subject_id","visit_id","anatomy","side","mode",
    "operator_id","window","quality","finding","frequency_mhz","depth_mm","gain_db",
    "prf_hz","wall_filter_hz","probe_pressure_kpa","phase","reference_status","source_sha256"),
    type=c(rep("character",10),rep("numeric",6),rep("character",3)),
    meaning=c("Unique acquisition key","Pseudonymous participant key","Visit or experimental stage",
      "Anatomical target","left/right/midline/not_applicable","B/colour/power/spectral/microvascular/CEUS",
      "Pseudonymous operator key","Acoustic window or view","adequate/limited/uninterpretable/not_assessed",
      "positive/negative/indeterminate/not_assessed","Transmit frequency in MHz","Imaging depth in mm",
      "Recorded device gain in dB; device-specific","Pulse repetition frequency in Hz",
      "Wall filter in Hz","Probe pressure if measured; not cuff pressure",
      "Explicit cardiac/respiratory/acquisition phase","Reference assessment; not inferred from findings",
      "SHA-256 of source file; optional until linkage"),stringsAsFactors=FALSE)
}

#' @rdname acquisition_dictionary
#' @export
acquisition_template <- function() {
  d <- acquisition_dictionary()
  stats::setNames(as.data.frame(lapply(d$type,function(t) if(t=="numeric") numeric() else character())),d$field)
}

#' Validate an acquisition registry
#' @param data Data frame containing every field in `acquisition_dictionary()`.
#' @return The data invisibly on success. Stops on invalid keys, types, settings
#'   or categories. Numeric settings may be NA when not recorded.
#' @export
#' @examples
#' validate_acquisitions(acquisition_template())
validate_acquisitions <- function(data) {
  dict <- acquisition_dictionary()
  if(!is.data.frame(data) || !all(dict$field %in% names(data)))
    .stop("Registry must contain every acquisition_dictionary() field.")
  for(i in seq_len(nrow(dict))) {
    z <- data[[dict$field[i]]]
    if(dict$type[i]=="numeric") {
      if(!is.numeric(z) || any(!is.finite(z) & !is.na(z))) .stop("Invalid numeric field: ",dict$field[i])
      if(dict$field[i]!="gain_db" && any(z<0,na.rm=TRUE)) .stop("Negative acquisition setting: ",dict$field[i])
      if(dict$field[i] %in% c("frequency_mhz","depth_mm") && any(z==0,na.rm=TRUE))
        .stop("Frequency and depth must be positive when recorded.")
    } else if(!is.character(z)) .stop("Expected character field: ",dict$field[i])
  }
  if(!nrow(data)) return(invisible(data))
  for(k in c("acquisition_id","subject_id","visit_id","anatomy","operator_id")) .text(data[[k]],k)
  if(anyDuplicated(data$acquisition_id)) .stop("acquisition_id must be unique.")
  choices <- list(side=c("left","right","midline","not_applicable"),
    mode=c("B","colour","power","spectral","microvascular","CEUS"),
    quality=c("adequate","limited","uninterpretable","not_assessed"),
    finding=c("positive","negative","indeterminate","not_assessed"))
  for(k in names(choices)) if(anyNA(data[[k]]) || any(!data[[k]] %in% choices[[k]])) .stop("Invalid category in ",k)
  if(any(data$quality=="uninterpretable" & data$finding %in% c("positive","negative")))
    .stop("Uninterpretable acquisitions cannot be coded as positive or negative.")
  h <- data$source_sha256
  if(any(!is.na(h) & nzchar(h) & !grepl("^[a-fA-F0-9]{64}$",h))) .stop("Invalid source_sha256.")
  invisible(data)
}

#' Export an acquisition sheet and its dictionary
#' @param data Valid acquisition registry.
#' @param file Destination CSV; the dictionary is written beside it.
#' @param overwrite Allow replacing existing files, default FALSE.
#' @return Paths of the two written files, invisibly.
#' @export
#' @examples
#' f <- tempfile(fileext=".csv")
#' paths <- write_acquisitions(acquisition_template(), f)
#' unlink(paths)
write_acquisitions <- function(data,file,overwrite=FALSE) {
  validate_acquisitions(data); .text(file,"file")
  if(length(file)!=1) .stop("file must be one path.")
  paths <- c(file,paste0(file,".dictionary.csv"))
  if(!isTRUE(overwrite) && any(file.exists(paths))) .stop("Destination exists; use overwrite=TRUE explicitly.")
  utils::write.csv(data,paths[1],row.names=FALSE,na="")
  utils::write.csv(acquisition_dictionary(),paths[2],row.names=FALSE)
  invisible(paths)
}

#' Describe completeness of eFAST research windows
#' @param data Registry rows for one examination.
#' @param expected Expected window labels, supplied by the research protocol.
#' @return One row per expected window with counts and review status. No combined
#'   diagnostic result is inferred. A repeated positive and negative is discordant.
#' @export
#' @examples
#' efast_completeness(acquisition_template(), c("RUQ","LUQ","pelvis","cardiac"))
efast_completeness <- function(data,expected) {
  validate_acquisitions(data); .text(expected,"expected")
  if(anyDuplicated(expected)) .stop("expected windows must be unique.")
  if(nrow(unique(data[c("subject_id","visit_id")]))>1) .stop("Supply one subject and visit.")
  do.call(rbind,lapply(expected,function(w) {
    d <- data[!is.na(data$window) & data$window==w,,drop=FALSE]
    f <- unique(d$finding[d$quality=="adequate"])
    status <- if(!nrow(d)) "missing" else if(all(c("positive","negative") %in% f)) "discordant" else
      if("positive" %in% f) "positive_observed" else if("negative" %in% f) "negative_observed" else "requires_review"
    data.frame(window=w,acquisitions=nrow(d),adequate=sum(d$quality=="adequate"),status=status)
  }))
}
