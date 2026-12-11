test_that("known spatial planes reconstruct exactly with complete coverage", {
  e<-sono_example("sweep")
  for(method in c("nearest","trilinear")) {
    v<-reconstruct_volume(e$image,e$poses,c(1,1,1),method=method)
    expect_equal(v$values,e$truth$values)
    expect_true(all(v$weights==1))
    expect_equal(v$origin_mm,c(0,0,0))
  }
  expect_error(reconstruct_volume(e$image,e$poses,c(0.01,0.01,0.01)),"max_voxels")
  bad<-e$poses;bad[1,1,1]<-2
  expect_error(reconstruct_volume(e$image,bad,c(1,1,1)),"orthonormal")
  bad<-e$poses;bad[4,4,1]<-2
  expect_error(reconstruct_volume(e$image,bad,c(1,1,1)),"homogeneous")
})

test_that("splatting weights conserve sample mass and do not fill holes", {
  x<-sono_image(array(c(0.2,0.8),c(1,1,2)),c(1,1),calibration="known")
  poses<-parallel_poses(c(0,3))
  v<-reconstruct_volume(x,poses,c(1,1,1))
  expect_equal(as.vector(v$values),c(0.2,NA,NA,0.8))
  expect_equal(as.vector(v$weights),c(1,0,0,1))
  poses[1,4,]<-0.25;poses[2,4,]<-0.5
  v<-reconstruct_volume(x,poses,c(1,1,1))
  expect_equal(sum(v$weights),2)
  expect_equal(sum(v$values*v$weights,na.rm=TRUE),1)
  expect_true(anyNA(v$values))
  same<-array(rep(diag(4),2),c(4,4,2))
  v<-reconstruct_volume(x,same,c(1,1,1))
  expect_equal(as.numeric(v$values),0.5)
  expect_equal(as.numeric(v$weights),2)
})

test_that("world geometry, sampling and voxel surfaces have exact dimensions", {
  rot<-rbind(c(0,-1,0),c(1,0,0),c(0,0,1))
  v<-sono_volume(array(0.8,c(3,4,5)),c(1,2,3),c(10,20,30),rot)
  expect_equal(voxel_to_world(v,rbind(c(1,1,1),c(3,4,5))),rbind(c(10,20,30),c(4,22,42)))
  s<-downsample_volume(v,2)
  expect_equal(dim(s$values),c(2,2,3));expect_equal(s$spacing_mm,c(2,4,6))
  expect_equal(voxel_to_world(s,rbind(c(2,2,3))),voxel_to_world(v,rbind(c(3,3,5))))
  one<-sono_volume(array(1,c(1,1,1)),c(2,4,6),c(10,20,30))
  m<-surface_mesh(one)
  expect_equal(nrow(m$triangles),12)
  expect_equal(apply(m$vertices,2,min),c(9,18,27))
  expect_equal(apply(m$vertices,2,max),c(11,22,33))
  pair<-surface_mesh(sono_volume(array(1,c(2,1,1)),c(1,1,1)))
  expect_equal(nrow(pair$triangles),20)
  expect_error(surface_mesh(v,max_faces=1),"max_faces")
  expect_error(sono_volume(array(NA_real_,c(2,2,2)),c(1,1,1),weights=array(1,c(2,2,2))),"zero weights")
  expect_error(voxel_to_world(v,rbind(c(0,1,1))),"outside")
  expect_error(sono_volume(array(0,c(2,2,2)),c(1,0,1)),"positive")
})

test_that("exports preserve geometry, bytes and zero-based faces", {
  v<-sono_volume(array(seq(0,1,length.out=24),c(2,3,4)),c(1,2,3),c(4,5,6))
  f<-tempfile(fileext=".nrrd");p<-tempfile(fileext=".ply");on.exit(unlink(c(f,p)))
  write_sono_nrrd(v,f)
  con<-file(f,"rb");header<-character()
  repeat {line<-readLines(con,n=1,warn=FALSE);if(!length(line)||line=="") break;header<-c(header,line)}
  vals<-readBin(con,"double",n=24,size=8,endian="little");close(con)
  expect_equal(vals,as.numeric(v$values));expect_true("sizes: 2 3 4" %in% header)
  expect_true("space origin: (4,5,6)" %in% header)
  expect_error(write_sono_nrrd(v,f),"exists")
  mesh<-surface_mesh(v,level=0.5);write_sono_ply(mesh,p)
  txt<-readLines(p);n<-which(txt=="end_header")
  faces<-read.table(text=paste(tail(txt,nrow(mesh$triangles)),collapse="\n"))
  expect_equal(as.matrix(faces[,2:4])+1,mesh$triangles,ignore_attr=TRUE)
  expect_equal(length(txt)-n,nrow(mesh$vertices)+nrow(mesh$triangles))
  expect_error(write_sono_ply(mesh,p),"exists")
})

test_that("vendor volume geometry conflicts require an explicit resolution", {
  ds<-dicomr::dicom_dataset(Modality="US",Manufacturer="Eigen",ManufacturerModelName="Artemis",
    NumberOfSlices=3L,PixelSpacing=c(0.4,0.4))
  ds<-dicomr::dcm_set(ds,"1129,0010","Eigen, Inc",vr="LO")
  ds<-dicomr::dcm_set(ds,"1129,1016",0.2,vr="DS")
  ds<-dicomr::dcm_set_pixel_data(ds,array(0:59,c(3,4,5)),photometric_interpretation="MONOCHROME2",bits_allocated=8)
  f<-tempfile(fileext=".dcm");on.exit(unlink(f));dicomr::write_dicom(ds,f)
  expect_error(read_artemis_volume(f),"disagree")
  v<-read_artemis_volume(f,spacing_source="pixel_spacing")
  expect_equal(v$spacing_mm,rep(0.4,3))
  expect_equal(as.vector(v$values),as.vector(aperm(array(0:59,c(3,4,5)),c(3,2,1)))/255)
  expect_equal(read_artemis_volume(f,spacing_source="private")$spacing_mm,rep(0.2,3))
  expect_error(read_artemis_volume(f,max_samples=10),"oversized")
})
