#' Construct a spatial ultrasound volume
#' @param values Numeric 3D array in x,y,z order. NA denotes unobserved voxels;
#'   finite values must be in 0 to 1.
#' @param spacing_mm Positive voxel sizes c(x,y,z), in mm.
#' @param origin_mm World coordinates of the first voxel centre.
#' @param direction Orthonormal 3-by-3 direction matrix, columns are voxel axes.
#' @param weights Optional nonnegative observation weights with the same shape.
#' @param provenance List describing source, coordinate convention and processing.
#' @return A `sono_volume`. The default coordinate frame is local, not patient anatomy.
#' @export
#' @examples
#' v <- sono_volume(array(0.5,c(5,6,7)), c(1,1,2))
#' v
sono_volume <- function(values,spacing_mm,origin_mm=c(0,0,0),direction=diag(3),
                        weights=NULL,provenance=list()) {
  if(!is.numeric(values) || length(dim(values))!=3 || any(dim(values)<1) ||
     any(is.infinite(values)) || any(values<0 | values>1,na.rm=TRUE))
    .stop("values must be a 3D array in [0,1], with NA for unobserved voxels.")
  .numbers(spacing_mm,"spacing_mm",3,TRUE);.numbers(origin_mm,"origin_mm",3)
  .rotation(direction,"direction")
  if(!is.list(provenance)) .stop("provenance must be a list.")
  if(is.null(weights)) weights<-array(as.numeric(!is.na(values)),dim(values))
  if(!is.numeric(weights) || !identical(dim(weights),dim(values)) ||
     any(!is.finite(weights)) || any(weights<0) || any((weights==0)!=is.na(values)))
    .stop("weights must match values; zero weights must correspond exactly to NA voxels.")
  structure(list(values=values,spacing_mm=spacing_mm,origin_mm=origin_mm,
                 direction=direction,weights=weights,provenance=provenance),class="sono_volume")
}
.rotation <- function(x,name) {
  if(!is.matrix(x) || !identical(dim(x),c(3L,3L)) || !is.numeric(x) ||
     any(!is.finite(x)) || max(abs(crossprod(x)-diag(3)))>1e-6 || abs(det(x)-1)>1e-6)
    .stop(name," must be a proper orthonormal 3-by-3 rotation.")
}
.volume <- function(x) {
  if(!inherits(x,"sono_volume")) .stop("x must be a sono_volume.")
  invisible(x)
}
#' @export
print.sono_volume <- function(x,...) {
  cat("Ultrasound volume:",paste(dim(x$values),collapse=" x "),"voxels (x,y,z)\n")
  cat("Spacing:",paste(x$spacing_mm,collapse=" x "),"mm; observed:",
      round(100*mean(x$weights>0),1),"%\n")
  invisible(x)
}

#' Map voxel centres to world coordinates
#' @param x A `sono_volume`.
#' @param ijk Numeric matrix with three columns of one-based voxel indices.
#'   Fractional coordinates are allowed within the volume.
#' @return Matrix of world x,y,z coordinates in mm.
#' @export
#' @examples
#' v <- sono_volume(array(0,c(3,4,5)),c(1,2,3))
#' voxel_to_world(v,rbind(c(1,1,1),c(3,4,5)))
voxel_to_world <- function(x,ijk) {
  .volume(x)
  if(!is.matrix(ijk) || ncol(ijk)!=3 || !nrow(ijk)) .stop("ijk must be an N-by-3 matrix.")
  .numbers(ijk,"ijk")
  if(any(ijk<1) || any(sweep(ijk,2,dim(x$values),">") )) .stop("Voxel coordinate outside volume.")
  t(x$direction %*% t(sweep(ijk-1,2,x$spacing_mm,"*"))) +
    matrix(x$origin_mm,nrow(ijk),3,byrow=TRUE)
}

#' Create calibrated parallel sweep poses
#' @param positions_mm Strictly increasing slice positions along local z in mm.
#' @return Array of 4-by-4 image-mm-to-world transforms, one per frame.
#' @export
#' @examples
#' parallel_poses(seq(0,10,by=2))
parallel_poses <- function(positions_mm) {
  .numbers(positions_mm,"positions_mm")
  if(any(diff(positions_mm)<=0)) .stop("Slice positions must be strictly increasing.")
  poses<-array(rep(diag(4),length(positions_mm)),c(4,4,length(positions_mm)))
  poses[3,4,]<-positions_mm
  poses
}

#' Reconstruct a volume from calibrated ultrasound planes
#'
#' Poses map local image millimetres (column-1 times x spacing, row-1 times y
#' spacing, z=0) to a common world frame. Probe-to-tracker poses alone are
#' insufficient: include image-to-probe calibration before calling. Values are
#' averaged using sample weights; holes remain NA. No hole filling is performed.
#' @param x Calibrated grayscale `sono_image`, one frame per spatial plane.
#' @param poses 4-by-4-by-frame proper rigid transforms from image mm to world mm.
#' @param spacing_mm Output voxel sizes c(x,y,z).
#' @param roi Logical valid-image mask; defaults to the calibrated rectangle.
#' @param method Nearest-voxel or trilinear splatting.
#' @param max_voxels Allocation limit for the output grid.
#' @return A `sono_volume` with observation weights and reconstruction provenance.
#' @export
#' @examples
#' e <- sono_example("sweep")
#' v <- reconstruct_volume(e$image,e$poses,c(1,1,1))
#' v
reconstruct_volume <- function(x,poses,spacing_mm,roi=NULL,
                               method=c("trilinear","nearest"),max_voxels=2e6) {
  .image(x);method<-match.arg(method)
  .numbers(spacing_mm,"spacing_mm",3,TRUE);.scalar(max_voxels,"max_voxels",1)
  if(is.null(x$spacing_mm)) .stop("Reconstruction requires image calibration.")
  if(dim(x$pixels)[4]!=1) .stop("Reconstruct grayscale planes; select and document a channel first.")
  nf<-dim(x$pixels)[3]
  if(!is.numeric(poses) || !identical(dim(poses),c(4L,4L,nf)) || any(!is.finite(poses)))
    .stop("poses must be a finite 4-by-4-by-frame array.")
  for(f in seq_len(nf)) {
    .rotation(poses[1:3,1:3,f],"pose rotation")
    if(max(abs(poses[4,,f]-c(0,0,0,1)))>1e-8) .stop("Invalid homogeneous pose row.")
  }
  if(is.null(roi)) roi<-roi_rectangle(dim(x$pixels)[1:2],x$bounds)
  .mask(roi,dim(x$pixels)[1:2],"roi");.mask_within(x,roi)
  ij<-which(roi,arr.ind=TRUE)
  local<-rbind((ij[,2]-1)*x$spacing_mm[1],(ij[,1]-1)*x$spacing_mm[2],0,1)
  if(ncol(local)*nf>5e7) .stop("Reconstruction exceeds the 50 million input-sample limit.")
  limits<-vapply(seq_len(nf),function(f) {
    w<-poses[1:3,,f]%*%local
    c(apply(w,1,min),apply(w,1,max))
  },numeric(6))
  origin<-floor(apply(limits[1:3,,drop=FALSE],1,min)/spacing_mm)*spacing_mm
  extent<-apply(limits[4:6,,drop=FALSE],1,max)
  dims<-as.integer(ceiling((extent-origin)/spacing_mm)+1)
  if(anyNA(dims) || any(dims<1) || prod(dims)>max_voxels) .stop("Output grid exceeds max_voxels; increase spacing.")
  total<-weight<-numeric(prod(dims)); inserted<-0
  add <- function(indices,w,v) {
    good<-w>0 & apply(indices>=0 & sweep(indices,1,dims,"<"),2,all)
    if(!any(good)) return(invisible(NULL))
    indices<-indices[,good,drop=FALSE];w<-w[good];v<-v[good]
    key<-1+indices[1,]+dims[1]*(indices[2,]+dims[2]*indices[3,])
    grouped<-rowsum(cbind(w*v,w),group=key,reorder=FALSE)
    ids<-as.integer(rownames(grouped))
    total[ids]<<-total[ids]+grouped[,1];weight[ids]<<-weight[ids]+grouped[,2]
    invisible(NULL)
  }
  for(f in seq_len(nf)) {
    coords<-sweep(sweep(poses[1:3,,f]%*%local,1,origin,"-"),1,spacing_mm,"/")
    val<-sono_frame(x,f)[roi]
    if(method=="nearest") add(floor(coords+0.5),rep(1,length(val)),val) else {
      lo<-floor(coords);a<-coords-lo
      for(dx in 0:1) for(dy in 0:1) for(dz in 0:1) {
        delta<-c(dx,dy,dz)
        w<-apply(ifelse(matrix(delta,3,ncol(a))==1,a,1-a),2,prod)
        add(lo+delta,w,val)
      }
    }
    inserted<-inserted+length(val)
  }
  values<-rep(NA_real_,length(weight));ok<-weight>0;values[ok]<-pmin(1,pmax(0,total[ok]/weight[ok]))
  sono_volume(array(values,dims),spacing_mm,origin,weights=array(weight,dims),
    provenance=list(method=method,input_frames=nf,input_samples=inserted,
                    coordinate_frame="caller-supplied world millimetres",
                    source=x$provenance,hole_filling=FALSE))
}

#' Read a documented Eigen Artemis 3D ultrasound object
#'
#' Recognises the Eigen private creator and isotropic VoxelSize encoding.
#' Returns voxel-local coordinates, not a claimed patient anatomical frame.
#' The source is already spatially reconstructed; no temporal stack is inferred.
#' @param file A DICOM file from the documented Eigen Artemis encoding.
#' @param max_samples Maximum decoded sample count.
#' @param spacing_source Use consistent standard/private spacing by default,
#'   or explicitly choose pixel_spacing, private, or pixel_aspect_ratio when
#'   resolving a documented vendor discrepancy. The decision is recorded.
#' @return A `sono_volume` in column,row,slice order, with source hash.
#' @export
#' @examples
#' \dontrun{
#' v <- read_artemis_volume("artemis.dcm")
#' }
read_artemis_volume <- function(file,max_samples=5e7,
  spacing_source=c("consistent","pixel_spacing","private","pixel_aspect_ratio")) {
  .scalar(max_samples,"max_samples",1)
  spacing_source<-match.arg(spacing_source)
  ds<-dicomr::read_dicom(file,stop_before_pixels=TRUE)
  creator<-dicomr::dcm_get(ds,"1129,0010")
  if(!identical(as.character(ds$Modality),"US") || is.null(creator) ||
     !grepl("Eigen",as.character(creator),fixed=TRUE) ||
     !identical(as.character(ds$Manufacturer),"Eigen") ||
     !identical(as.character(ds$ManufacturerModelName),"Artemis") ||
     is.null(ds$NumberOfSlices)) .stop("Not a supported Eigen Artemis volume.")
  private<-as.numeric(dicomr::dcm_get(ds,"1129,1016"))
  .scalar(private,"Eigen VoxelSize",.Machine$double.eps)
  info<-dicomr::dcm_pixel_info(ds)
  if(info$samples_per_pixel!=1 || !info$photometric_interpretation %in% c("MONOCHROME1","MONOCHROME2") ||
     info$frames<2 || prod(c(info$rows,info$columns,info$frames))>max_samples)
    .stop("Unsupported or oversized Artemis pixel layout.")
  if(!is.null(ds$NumberOfSlices) && as.numeric(ds$NumberOfSlices)!=info$frames)
    .stop("NumberOfSlices disagrees with NumberOfFrames.")
  standard<-as.numeric(ds$PixelSpacing)
  aspect<-as.numeric(ds$PixelAspectRatio)/1000
  if(length(standard) && (length(standard)!=2 || any(!is.finite(standard)) ||
      any(standard<=0) || abs(diff(standard))>1e-6)) .stop("Invalid isotropic PixelSpacing.")
  if(spacing_source=="consistent" && length(standard) && any(abs(standard-private)>1e-6))
    .stop("Standard and private voxel spacing disagree; choose spacing_source explicitly after review.")
  voxel<-switch(spacing_source,consistent=if(length(standard)) standard[1] else private,
    pixel_spacing=standard[1],private=private,pixel_aspect_ratio=aspect[1])
  .scalar(voxel,"Selected voxel spacing",.Machine$double.eps)
  if(spacing_source=="pixel_aspect_ratio" &&
     (length(aspect)!=2 || any(!is.finite(aspect)) || abs(diff(aspect))>1e-6))
    .stop("Invalid isotropic vendor PixelAspectRatio.")
  if(info$pixel_representation!=0 || info$bits_stored<1 || info$bits_stored>16)
    .stop("Unsupported Artemis pixel representation.")
  ds<-dicomr::read_dicom(file)
  z<-dicomr::dcm_pixel_array(ds)
  dim(z)<-c(info$frames,info$rows,info$columns)
  z<-aperm(z,c(3,2,1))/(2^info$bits_stored-1)
  if(info$photometric_interpretation=="MONOCHROME1") z<-1-z
  sono_volume(z,rep(voxel,3),provenance=list(
    sha256=digest::digest(file=file,algo="sha256"),encoding="Eigen Artemis isotropic 3D US",
    coordinate_frame="voxel-local x=column,y=row,z=slice; not patient orientation",
    geometry_source=spacing_source,spacing_candidates=list(private=private,pixel_spacing=standard,
      pixel_aspect_ratio=aspect),decoder=paste("dicomr",utils::packageVersion("dicomr"))))
}

#' Subsample a volume for bounded display
#' @param x A `sono_volume`.
#' @param factor Integer sampling strides c(x,y,z), or one common stride.
#' @return A volume with adjusted spacing and unchanged first-voxel origin.
#'   This is nearest-sample display reduction without antialias filtering;
#'   quantitative segmentation should use the original resolution.
#' @export
#' @examples
#' downsample_volume(sono_example("volume"),2)
downsample_volume <- function(x,factor=2L) {
  .volume(x)
  if(length(factor)==1) factor<-rep(factor,3)
  .numbers(factor,"factor",3,TRUE)
  if(any(factor!=floor(factor))) .stop("factor must contain integer strides.")
  idx<-lapply(seq_len(3),function(i) seq.int(1,dim(x$values)[i],by=factor[i]))
  p<-x$provenance;p$display_sampling_stride<-factor
  sono_volume(x$values[idx[[1]],idx[[2]],idx[[3]],drop=FALSE],x$spacing_mm*factor,
    x$origin_mm,x$direction,x$weights[idx[[1]],idx[[2]],idx[[3]],drop=FALSE],p)
}

#' Export a volume as an attached raw NRRD file
#' @param x A `sono_volume`.
#' @param file Output .nrrd filename.
#' @param overwrite Whether to replace an existing file.
#' @return The path invisibly. NA voxels remain IEEE NaN, and geometry is in mm.
#' @export
#' @examples
#' f <- tempfile(fileext=".nrrd")
#' write_sono_nrrd(sono_volume(array(0,c(2,3,4)),c(1,2,3)),f)
#' unlink(f)
write_sono_nrrd <- function(x,file,overwrite=FALSE) {
  .volume(x);.text(file,"file")
  if(length(file)!=1) .stop("file must be one path.")
  if(file.exists(file) && !isTRUE(overwrite)) .stop("Destination exists.")
  dirs<-sweep(x$direction,2,x$spacing_mm,"*")
  vec<-function(v) paste0("(",paste(format(v,scientific=FALSE,trim=TRUE,digits=16),collapse=","),")")
  header<-c("NRRD0005","type: double","dimension: 3","space dimension: 3",
    paste("sizes:",paste(dim(x$values),collapse=" ")),
    paste("space directions:",paste(apply(dirs,2,vec),collapse=" ")),
    paste("space origin:",vec(x$origin_mm)), 'space units: "mm" "mm" "mm"',
    "encoding: raw","endian: little", "")
  con<-file(file,"wb");on.exit(close(con))
  writeBin(charToRaw(paste0(paste(header,collapse="\n"),"\n")),con)
  writeBin(as.double(x$values),con,size=8,endian="little")
  invisible(file)
}
