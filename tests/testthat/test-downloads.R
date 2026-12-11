test_that("archive repackaging is accepted only when every pinned member matches", {
  file <- test_path("fixtures","synthetic-package.zip")
  altered <- test_path("fixtures","synthetic-package-altered.zip")
  source <- system.file("extdata","synthetic-us.dcm",package="sonographR")
  licence <- charToRaw("Synthetic fixture released under MIT.\n")
  members <- data.frame(id="test",member=c("synthetic-us.dcm","LICENSE"),
    bytes=c(file.info(source)$size,length(licence)),
    sha256=c(digest::digest(file=source,algo="sha256"),
             digest::digest(licence,algo="sha256",serialize=FALSE)))
  row <- data.frame(id="test",filename="test.zip",sha256=paste(rep("0",64),collapse=""),
                    license="MIT",url="https://example.invalid/not-requested")
  testthat::local_mocked_bindings(.download_members=function() members,
                                  ultrasound_downloads=function() row)
  verified <- sonographR:::.verify_download(file,row)
  expect_true(verified$ok)
  expect_equal(verified$method,"archive_members_sha256")
  expect_equal(verified$actual_sha256,digest::digest(file=file,algo="sha256"))
  expect_false(sonographR:::.verify_download(altered,row)$ok)

  folder <- tempfile();dir.create(folder);on.exit(unlink(folder,recursive=TRUE))
  file.copy(file,file.path(folder,"test.zip"))
  downloaded <- download_ultrasound("test",folder)
  receipt <- utils::read.csv(paste0(downloaded,".receipt.csv"))
  expect_equal(receipt$actual_sha256,verified$actual_sha256)
  expect_equal(receipt$verification,"archive_members_sha256")
  expect_equal(sort(list.files(folder)),c("test.zip","test.zip.receipt.csv"))
  file.copy(altered,file.path(folder,"test.zip"),overwrite=TRUE)
  expect_error(download_ultrasound("test",folder),"different checksum")
  expect_equal(digest::digest(file=file.path(folder,"test.zip"),algo="sha256"),
               digest::digest(file=altered,algo="sha256"))

  members$sha256[1] <- paste(rep("f",64),collapse="")
  expect_false(sonographR:::.verify_download(file,row)$ok)
  members <- members[1,,drop=FALSE]
  expect_false(sonographR:::.verify_download(file,row)$ok)
  members$member <- "../escape"
  expect_false(sonographR:::.verify_download(file,row)$ok)
  expect_false(any(grepl("sono-verify-",list.files(folder))))
})
