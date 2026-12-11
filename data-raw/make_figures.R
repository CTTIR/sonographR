# Reproducible README figures. Optional argument: root of downloaded data.
args<-commandArgs(TRUE)
library(sonographR)
dir.create("man/figures",showWarnings=FALSE,recursive=TRUE)
draw<-function(name,expr,width=1800,height=900) {
  grDevices::png(file.path("man/figures",name),width=width,height=height,res=180,type="cairo",bg="white")
  on.exit(grDevices::dev.off())
  graphics::par(mar=c(6,4.5,3.5,1.2),col.axis="#475569",col.lab="#334155",col.main="#172B3A")
  force(expr)
}
draw("workflow.png",{
  par(mfrow=c(1,2))
  e<-sono_example("doppler");plot_sono(e$image,roi=e$roi,main="1  Measure a reviewed ROI")
  f<-signal_fraction(colour_signal(e$image,e$roi),e$roi)
  mtext(sprintf("Synthetic Doppler | signal area %.1f%%",f$percent),side=1,line=4.8,cex=0.8)
  c<-sono_example("cine");curve<-time_intensity(c$image,c$roi)
  plot(curve$time_s,curve$intensity,type="o",pch=16,col="#247C8B",lwd=2,
       xlab="Time (s)",ylab="Mean display intensity",main="2  Preserve acquisition timing")
  mtext("Synthetic cine | no clinical perfusion claim",side=1,line=4.8,cex=0.8)
})
draw("reconstruction.png",{
  par(mfrow=c(1,2))
  e<-sono_example("sweep");v<-reconstruct_volume(e$image,e$poses,c(1,1,1))
  plot_sono(e$image,frame=10,main="Known spatial acquisition")
  mtext("Synthetic central plane | 1 mm pixels",side=1,line=4.8,cex=0.8)
  plot_surface(surface_mesh(v,level=0.65),main="Reconstructed voxel boundary")
  mtext("Synthetic 3D | all voxel values match truth",side=1,line=4.8,cex=0.8)
})
draw("paired-study.png",{
  d<-aggregate_repeats(sono_example("study"));d<-subset(d,mode=="power")
  b<-subset(d,stage=="baseline",select=c(subject_id,mean));c<-subset(d,stage=="challenge",select=c(subject_id,mean))
  z<-merge(b,c,by="subject_id")
  matplot(1:2,t(as.matrix(z[c("mean.x","mean.y")])),type="l",lty=1,lwd=2,
    col=adjustcolor("#247C8B",alpha.f=0.5),xaxt="n",xlab="Stage",ylab="Signal area (%)",
    main="Within-participant analysis after averaging technical repeats")
  axis(1,1:2,c("Baseline","Challenge"));points(1:2,colMeans(z[c("mean.x","mean.y")]),pch=19,cex=1.5,col="#D76532")
  mtext("Synthetic observations | 18 participants | three repeats per stage and mode",side=1,line=4.8,cex=0.8)
},width=1500,height=900)
if(length(args)) {
  root<-args[1]
  prostate<-file.path(root,"prostate","Prostate-MRI-US-Biopsy-0001","00000001.dcm")
  if(file.exists(prostate)) {
    v<-read_artemis_volume(prostate,spacing_source="pixel_spacing")
    draw("real-volume.png",plot_volume(downsample_volume(v,3),
      main="Real 3D ultrasound | TCIA Prostate-MRI-US-Biopsy-0001 | CC BY 4.0"),height=720)
  }
  liver<-file.path(root,"liver","LiverUS-107","00000001.dcm")
  if(file.exists(liver)) {
    x<-read_ultrasound(liver,region=1,frames=1)
    x<-crop_ultrasound(x,x$bounds)
    draw("real-liver.png",plot_sono(x,main="Real ultrasound | TCIA LiverUS-107 | CC BY 4.0"),width=1100,height=1100)
  }
}
