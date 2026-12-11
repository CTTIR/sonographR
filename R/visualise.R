#' Plot an ultrasound frame and optional ROI boundary
#' @param x A `sono_image`.
#' @param frame One-based frame number.
#' @param roi Optional logical ROI.
#' @param main Plot title.
#' @param ... Additional graphics arguments passed to `plot()`.
#' @return x invisibly. Axes are pixel coordinates; physical measurements use
#'   the calibration APIs rather than inferring a global screen scale.
#' @export
#' @examples
#' e <- sono_example("doppler")
#' plot_sono(e$image,roi=e$roi,main="Synthetic Doppler")
plot_sono <- function(x,frame=1L,roi=NULL,main="Ultrasound",...) {
  .frame(x,frame)
  d<-dim(x$pixels)
  z<-sono_frame(x,frame,FALSE)
  raster<-if(length(dim(z))==2) grDevices::as.raster(z) else grDevices::as.raster(z)
  graphics::plot(NA,xlim=c(0.5,d[2]+0.5),ylim=c(d[1]+0.5,0.5),asp=1,
                 xaxs="i",yaxs="i",xlab="Column (pixel)",ylab="Row (pixel)",main=main,...)
  graphics::rasterImage(raster,0.5,d[1]+0.5,d[2]+0.5,0.5,interpolate=FALSE)
  if(!is.null(roi)) {
    .mask(roi,d[1:2],"roi",FALSE)
    if(nrow(roi)>1 && ncol(roi)>1) graphics::contour(seq_len(d[2]),seq_len(d[1]),t(roi*1),
      levels=0.5,add=TRUE,drawlabels=FALSE,col="#3EE6C4",lwd=2)
  }
  invisible(x)
}

#' Plot three orthogonal sections of a volume
#' @param x A `sono_volume`.
#' @param at Voxel indices c(x,y,z), default midplanes.
#' @param main Overall plot title.
#' @return x invisibly. Axes show local voxel-axis distances in millimetres;
#'   world orientation is available through `voxel_to_world()`.
#' @export
#' @examples
#' plot_volume(sono_example("volume"), main="Synthetic volume")
plot_volume <- function(x,at=NULL,main="Ultrasound volume") {
  .volume(x);d<-dim(x$values)
  if(any(d<2)) .stop("Orthogonal plots require at least two voxels per axis.")
  if(is.null(at)) at<-pmax(1,floor((d+1)/2))
  .numbers(at,"at",3)
  if(any(at!=floor(at)) || any(at<1 | at>d)) .stop("Invalid plane indices.")
  old<-graphics::par(mfrow=c(1,3),mar=c(4,4,3,1),oma=c(0,0,2,0));on.exit(graphics::par(old))
  coords<-lapply(seq_len(3),function(i) (seq_len(d[i])-1)*x$spacing_mm[i])
  plane<-list(x$values[,,at[3]],x$values[,at[2],],x$values[at[1],,])
  axes<-list(c(1,2),c(1,3),c(2,3));labels<-c("x (mm)","y (mm)","z (mm)")
  for(i in 1:3) {
    a<-axes[[i]]
    graphics::image(coords[[a[1]]],coords[[a[2]]],plane[[i]],col=grDevices::gray.colors(256,start=0,end=1),
      zlim=c(0,1),asp=1,xlab=labels[a[1]],ylab=labels[a[2]],main=c("xy plane","xz plane","yz plane")[i],useRaster=TRUE)
  }
  graphics::mtext(main,outer=TRUE,font=2)
  invisible(x)
}

#' Create a physical-coordinate voxel boundary mesh
#'
#' Each exposed voxel face becomes two triangles. This preserves the sampled
#' binary boundary without smoothing or inventing subvoxel anatomy. A display
#' intensity threshold is not an anatomical segmentation.
#' @param x A `sono_volume`.
#' @param mask Logical x,y,z array; default is observed intensity >= level.
#' @param level Display-intensity threshold in 0 to 1.
#' @param max_faces Maximum number of boundary quadrilaterals before triangulation.
#' @return A `sono_mesh` list with vertices in world mm and one-based triangle
#'   indices. Vertices are repeated per face to preserve sharp voxel edges.
#' @export
#' @examples
#' v <- sono_example("volume")
#' m <- surface_mesh(v,level=0.65)
#' dim(m$triangles)
surface_mesh <- function(x,mask=NULL,level=0.5,max_faces=1e5) {
  .volume(x);.scalar(level,"level",0,1);.scalar(max_faces,"max_faces",1,1e6,TRUE)
  d<-dim(x$values)
  if(is.null(mask)) mask<-!is.na(x$values) & x$values>=level
  if(!is.logical(mask) || !identical(dim(mask),d) || anyNA(mask) || !any(mask)) .stop("mask must be a nonempty logical volume.")
  if(any(mask & x$weights==0)) .stop("Surface mask includes unobserved voxels.")
  occupied<-which(mask,arr.ind=TRUE)
  shifts<-rbind(c(-1,0,0),c(1,0,0),c(0,-1,0),c(0,1,0),c(0,0,-1),c(0,0,1))
  corners<-list(rbind(c(-1,-1,-1),c(-1,-1,1),c(-1,1,1),c(-1,1,-1)),
    rbind(c(1,-1,-1),c(1,1,-1),c(1,1,1),c(1,-1,1)),
    rbind(c(-1,-1,-1),c(1,-1,-1),c(1,-1,1),c(-1,-1,1)),
    rbind(c(-1,1,-1),c(-1,1,1),c(1,1,1),c(1,1,-1)),
    rbind(c(-1,-1,-1),c(-1,1,-1),c(1,1,-1),c(1,-1,-1)),
    rbind(c(-1,-1,1),c(1,-1,1),c(1,1,1),c(-1,1,1)))
  faces<-vector("list",6);count<-0
  for(s in 1:6) {
    nb<-sweep(occupied,2,shifts[s,],"+")
    valid<-apply(nb>=1 & sweep(nb,2,d,"<="),1,all)
    hit<-rep(FALSE,nrow(nb));hit[valid]<-mask[nb[valid,,drop=FALSE]]
    faces[[s]]<-occupied[!hit,,drop=FALSE];count<-count+nrow(faces[[s]])
  }
  if(count>max_faces) .stop("Mesh exceeds max_faces; reduce volume resolution or restrict the mask.")
  vertices<-matrix(0,count*4,3);triangles<-matrix(0L,count*2,3);index<-0L
  for(s in 1:6) for(i in seq_len(nrow(faces[[s]]))) {
    c0<-faces[[s]][i,]-1
    points<-sweep(sweep(corners[[s]]/2,2,c0,"+"),2,x$spacing_mm,"*")
    points<-t(x$direction%*%t(points))+matrix(x$origin_mm,4,3,byrow=TRUE)
    vertices[index*4+1:4,]<-points
    triangles[index*2+1:2,]<-rbind(c(1,2,3),c(1,3,4))+index*4
    index<-index+1L
  }
  structure(list(vertices=vertices,triangles=triangles,
    provenance=list(method="exposed voxel faces",spacing_mm=x$spacing_mm,
                    coordinate_frame=x$provenance$coordinate_frame)),class="sono_mesh")
}
.mesh <- function(x) {
  if(!inherits(x,"sono_mesh") || !is.matrix(x$vertices) || !is.matrix(x$triangles) ||
     ncol(x$vertices)!=3 || ncol(x$triangles)!=3 || !nrow(x$triangles) ||
     any(!is.finite(x$vertices)) || anyNA(x$triangles) ||
     any(x$triangles<1 | x$triangles>nrow(x$vertices)) || any(x$triangles!=floor(x$triangles)))
    .stop("Invalid sono_mesh.")
}

#' Render a mesh with an orthographic camera
#' @param x A `sono_mesh`.
#' @param theta,phi Camera azimuth and elevation, degrees.
#' @param colour Surface colour.
#' @param main Plot title.
#' @return x invisibly. Static output uses base graphics without an OpenGL context.
#' @export
#' @examples
#' m <- surface_mesh(sono_example("volume"),level=0.65)
#' plot_surface(m,main="Synthetic structure; voxel boundary")
plot_surface <- function(x,theta=35,phi=25,colour="#35B7AA",main="Voxel boundary surface") {
  .mesh(x);.scalar(theta,"theta");.scalar(phi,"phi",-90,90)
  a<-theta*pi/180;b<-phi*pi/180
  rz<-rbind(c(cos(a),-sin(a),0),c(sin(a),cos(a),0),c(0,0,1))
  rx<-rbind(c(1,0,0),c(0,cos(b),-sin(b)),c(0,sin(b),cos(b)))
  v<-sweep(x$vertices,2,colMeans(x$vertices),"-")%*%t(rx%*%rz)
  t<-x$triangles;depth<-rowMeans(matrix(v[t,3],nrow(t),3));ord<-order(depth)
  rgb<-grDevices::col2rgb(colour)/255
  if(ncol(rgb)!=1) .stop("colour must specify one colour.")
  graphics::plot(NA,xlim=range(v[,1]),ylim=range(v[,2]),asp=1,xlab="Projected x (mm)",
                 ylab="Projected y (mm)",main=main)
  for(i in ord) {
    p<-v[t[i,],,drop=FALSE];u<-p[2,]-p[1,];w<-p[3,]-p[1,]
    n<-c(u[2]*w[3]-u[3]*w[2],u[3]*w[1]-u[1]*w[3],u[1]*w[2]-u[2]*w[1])
    shade<-0.35+0.65*abs(n[3])/sqrt(sum(n*n))
    graphics::polygon(p[,1],p[,2],col=grDevices::rgb(rgb[1]*shade,rgb[2]*shade,rgb[3]*shade),border=NA)
  }
  invisible(x)
}

#' Interactive ultrasound surface viewer
#' @param x A `sono_mesh`.
#' @param colour Surface colour.
#' @return An rgl htmlwidget. Requires the optional rgl package.
#' @export
#' @examples
#' \dontrun{
#' view_surface(surface_mesh(sono_example("volume"),level=0.65))
#' }
view_surface <- function(x,colour="#35B7AA") {
  .mesh(x)
  if(!requireNamespace("rgl",quietly=TRUE)) .stop("Install rgl for interactive viewing.")
  id<-rgl::open3d(useNULL=TRUE);on.exit(rgl::close3d(dev=id))
  rgl::shade3d(rgl::tmesh3d(t(x$vertices),t(x$triangles),homogeneous=FALSE),color=colour)
  rgl::axes3d();rgl::title3d(xlab="x (mm)",ylab="y (mm)",zlab="z (mm)")
  rgl::rglwidget()
}

#' Write a surface as ASCII PLY
#' @param x A `sono_mesh` in world millimetres.
#' @param file Output PLY filename.
#' @param overwrite Whether to replace an existing file.
#' @return Path invisibly. File face indices are zero based, as required by PLY.
#' @export
#' @examples
#' f <- tempfile(fileext=".ply")
#' write_sono_ply(surface_mesh(sono_example("volume"),level=0.65),f)
#' unlink(f)
write_sono_ply <- function(x,file,overwrite=FALSE) {
  .mesh(x);.text(file,"file")
  if(length(file)!=1) .stop("file must be one path.")
  if(file.exists(file) && !isTRUE(overwrite)) .stop("Destination exists.")
  con<-file(file,"wt");on.exit(close(con))
  writeLines(c("ply","format ascii 1.0","comment coordinates in millimetres",
    paste("element vertex",nrow(x$vertices)),"property double x","property double y","property double z",
    paste("element face",nrow(x$triangles)),"property list uchar int vertex_indices","end_header"),con)
  utils::write.table(x$vertices,con,row.names=FALSE,col.names=FALSE,quote=FALSE)
  utils::write.table(cbind(3L,x$triangles-1L),con,row.names=FALSE,col.names=FALSE,quote=FALSE)
  invisible(file)
}
