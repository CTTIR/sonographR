#' Catalogue of ultrasound data sources and verified demonstration downloads
#' @return A data frame of datasets, formats, licences, source URLs and intended
#'   use. `ultrasound_downloads()` lists checksum-pinned sample downloads.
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
#' and archives are retained as delivered; archives are not extracted. Review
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
  verify<-function(path) identical(tolower(digest::digest(file=path,algo="sha256")),tolower(row$sha256))
  if(file.exists(dest)) {
    if(!verify(dest)) .stop("Existing file has a different checksum; preserve it and choose a new directory.")
  } else {
    tmp<-tempfile("sono-download-",tmpdir=destdir)
    on.exit(unlink(tmp),add=TRUE)
    status<-utils::download.file(row$url,tmp,mode="wb",quiet=TRUE)
    if(status!=0 || !file.exists(tmp) || !verify(tmp)) .stop("Download failed checksum verification.")
    if(!file.rename(tmp,dest)) .stop("Cannot move verified download to destination.")
  }
  receipt<-row;receipt$verified_utc<-format(Sys.time(),tz="UTC",usetz=TRUE)
  receipt$actual_bytes<-file.info(dest)$size
  utils::write.csv(receipt,paste0(dest,".receipt.csv"),row.names=FALSE)
  invisible(dest)
}
