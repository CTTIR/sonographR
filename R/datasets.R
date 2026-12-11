#' Catalogue of ultrasound data sources and verified demonstration downloads
#' @return A data frame of datasets, formats, licences, source URLs and intended
#'   use. `ultrasound_downloads()` lists reference download hashes. Dynamically
#'   repackaged archives are verified against every pinned member hash.
#' @export
#' @examples
#' ultrasound_datasets()
ultrasound_datasets <- function() {
  utils::read.csv(system.file("extdata","datasets.csv",package="sonographR"),stringsAsFactors=FALSE)
}

#' @rdname ultrasound_datasets
#' @export
ultrasound_downloads <- function() {
  utils::read.csv(system.file("extdata","downloads.csv",package="sonographR"),stringsAsFactors=FALSE)
}

#' Download a checksum-pinned ultrasound demonstration file
#'
#' Downloads occur only when this function is explicitly called. Original files
#' and archives are retained as delivered. When a provider repackages a ZIP,
#' every member name, size and SHA-256 must match the pinned member manifest.
#' Verification extracts only those listed members to a temporary directory
#' and removes that directory afterwards. The receipt records the actual archive
#' hash and verification method. Review
#' the source licence and citation before reuse. No images are bundled with
#' the package except independently constructed synthetic fixtures.
#' @param id One sample ID from `ultrasound_downloads()`.
#' @param destdir Existing writable destination directory.
#' @param academic_use TRUE to confirm noncommercial academic use when the
#'   selected file has a CC BY-NC licence. It does not change licence terms.
#' @return Path invisibly, with a CSV receipt beside the verified file.
#' @export
#' @examples
#' \dontrun{
#' download_ultrasound("prostate-0001", destdir=tempdir())
#' }
download_ultrasound <- function(id,destdir,academic_use=FALSE) {
  .text(id,"id");.text(destdir,"destdir")
  if(length(id)!=1 || length(destdir)!=1 || !dir.exists(destdir)) .stop("Supply one ID and an existing destination directory.")
  catalog<-ultrasound_downloads();row<-catalog[catalog$id==id,,drop=FALSE]
  if(nrow(row)!=1) .stop("Unknown sample ID; inspect ultrasound_downloads().")
  if(grepl("NC",row$license,fixed=TRUE) && !isTRUE(academic_use))
    .stop("This sample is noncommercial; set academic_use=TRUE only for eligible use.")
  dest<-file.path(destdir,row$filename)
  if(file.exists(dest)) {
    verified<-.verify_download(dest,row)
    if(!verified$ok) .stop("Existing file has a different checksum; preserve it and choose a new directory.")
  } else {
    tmp<-tempfile("sono-download-",tmpdir=destdir)
    on.exit(unlink(tmp),add=TRUE)
    status<-utils::download.file(row$url,tmp,mode="wb",quiet=TRUE)
    if(status!=0 || !file.exists(tmp)) .stop("Download failed.")
    verified<-.verify_download(tmp,row)
    if(!verified$ok) .stop("Download failed checksum verification.")
    if(!file.rename(tmp,dest)) .stop("Cannot move verified download to destination.")
  }
  receipt<-row;receipt$verified_utc<-format(Sys.time(),tz="UTC",usetz=TRUE)
  receipt$actual_bytes<-file.info(dest)$size
  receipt$actual_sha256<-verified$actual_sha256
  receipt$verification<-verified$method
  utils::write.csv(receipt,paste0(dest,".receipt.csv"),row.names=FALSE)
  invisible(dest)
}


.download_members <- function() {
  utils::read.csv(system.file("extdata","download-members.csv",package="sonographR"),
                 stringsAsFactors=FALSE)
}

.verify_download <- function(path,row) {
  actual<-digest::digest(file=path,algo="sha256")
  result<-list(ok=identical(tolower(actual),tolower(row$sha256)),
               actual_sha256=actual,method="file_sha256")
  if(result$ok || !endsWith(row$filename,".zip")) return(result)
  manifest<-.download_members()
  members<-manifest[manifest$id==row$id,,drop=FALSE]
  # Only flat, explicitly pinned archive members are supported by this catalogue.
  if(!nrow(members) || anyDuplicated(members$member) ||
     any(!grepl("^[A-Za-z0-9][A-Za-z0-9_.-]*$",members$member))) return(result)
  listing<-suppressWarnings(tryCatch(utils::unzip(path,list=TRUE),error=function(e) NULL))
  if(is.null(listing) || nrow(listing)!=nrow(members) || anyDuplicated(listing$Name) ||
     !setequal(listing$Name,members$member)) return(result)
  listing<-listing[match(members$member,listing$Name),,drop=FALSE]
  if(any(listing$Length!=members$bytes)) return(result)
  folder<-tempfile("sono-verify-",tmpdir=dirname(path))
  if(!dir.create(folder)) .stop("Cannot create archive verification directory.")
  on.exit(unlink(folder,recursive=TRUE))
  extracted<-suppressWarnings(tryCatch(
    utils::unzip(path,files=members$member,exdir=folder),error=function(e) character()))
  files<-file.path(folder,members$member)
  if(length(extracted)!=length(files) || !all(file.exists(files)) ||
     any(file.info(files)$size!=members$bytes)) return(result)
  hashes<-vapply(files,function(f) digest::digest(file=f,algo="sha256"),character(1))
  result$ok<-all(tolower(hashes)==tolower(members$sha256))
  result$method<-"archive_members_sha256"
  result
}
