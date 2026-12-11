#' Deterministic synthetic ultrasound teaching examples
#' @param name One of doppler, cine, sweep, volume, study or classification.
#' @return An image/ROI list, a spatial volume, or a synthetic study data frame.
#'   No patient data are used. Examples do not encode a diagnostic cutoff.
#' @export
#' @examples
#' e <- sono_example("doppler")
#' plot_sono(e$image,roi=e$roi)
sono_example <- function(name=c("doppler","cine","sweep","volume","study","classification")) {
  name<-match.arg(name)
  if(name=="volume") {
    d<-c(36,30,24);g<-arrayInd(seq_len(prod(d)),d)
    q<-((g[,1]-18)/11)^2+((g[,2]-15)/8)^2+((g[,3]-12)/7)^2
    z<-array(ifelse(q<=1,0.8,0.12),d)
    return(sono_volume(z,c(0.8,0.8,1.2),provenance=list(source="synthetic ellipsoid",coordinate_frame="local mm")))
  }
  if(name=="study") {
    d<-expand.grid(subject_id=sprintf("S%02d",1:18),stage=c("baseline","challenge","recovery"),
                   mode=c("power","colour"),replicate=1:3,stringsAsFactors=FALSE)
    id<-match(d$subject_id,unique(d$subject_id))
    d$value<-pmax(0,1.5+id/8+ifelse(d$mode=="colour",2,0)+
      ifelse(d$stage=="challenge",1+0.8*sin(id),ifelse(d$stage=="recovery",0.1,0))+
      0.15*sin(id*3+d$replicate))
    return(d)
  }
  if(name=="classification") return(.seed(47,{
    id<-rep(sprintf("S%02d",1:60),each=2)
    signal<-stats::rnorm(120);subject<-rep(stats::rnorm(60,sd=0.4),each=2)
    data.frame(subject_id=id,signal=signal,outcome=stats::rbinom(120,1,stats::plogis(0.7*signal+subject)))
  }))
  nr<-64;nc<-80
  grid<-expand.grid(y=seq_len(nr),x=seq_len(nc))
  base<-matrix(pmin(1,pmax(0,0.16+0.22*abs(sin(grid$x*1.7+grid$y*0.9))*
    exp(-grid$y/100)+0.25*exp(-((grid$y-18-2*sin(grid$x/13))/1.4)^2))),nr,nc)
  roi<-roi_rectangle(c(nr,nc),c(12,24,68,54))
  if(name=="doppler") {
    sig<-roi & matrix((sin(grid$x/3)+cos(grid$y/2)>1.35),nr,nc)
    rgb<-array(rep(base,3),c(nr,nc,1,3))
    rgb[,,1,1][sig]<-0.95;rgb[,,1,2][sig]<-0.12;rgb[,,1,3][sig]<-0.05
    return(list(image=sono_image(rgb,c(0.3,0.3),calibration="Synthetic known spacing",
      provenance=list(source="synthetic Doppler phantom")),roi=roi,signal=sig))
  }
  if(name=="cine") {
    times<-seq(0,4,length.out=24)
    z<-array(0,c(nr,nc,length(times)))
    for(i in seq_along(times)) z[,,i]<-pmin(1,base+roi*0.4*exp(-((times[i]-2.2)/0.7)^2))
    return(list(image=sono_image(z,c(0.3,0.3),times,calibration="Synthetic known spacing"),roi=roi))
  }
  nf<-20;nr<-32;nc<-40;grid<-expand.grid(y=seq_len(nr),x=seq_len(nc))
  z<-array(0,c(nr,nc,nf));mask<-array(FALSE,dim(z))
  for(f in seq_len(nf)) {
    q<-((grid$x-20)/12)^2+((grid$y-16)/8)^2+((f-10)/6)^2
    mask[,,f]<-matrix(q<=1,nr,nc)
    z[,,f]<-matrix(ifelse(q<=1,0.8,0.1),nr,nc)
  }
  list(image=sono_image(z,c(1,1),calibration="Synthetic calibrated spatial sweep"),
       poses=parallel_poses(0:(nf-1)),truth=sono_volume(aperm(z,c(2,1,3)),c(1,1,1)),mask=mask)
}
