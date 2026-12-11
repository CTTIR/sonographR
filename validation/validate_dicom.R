# Run after installing the package. Raw data and output paths are explicit.
# Rscript validation/validate_dicom.R RAW_ROOT OUTPUT_DIRECTORY
args<-commandArgs(TRUE)
stopifnot(length(args)==2,dir.exists(args[1]))
dir.create(args[2],recursive=TRUE,showWarnings=FALSE)
library(sonographR)
files<-sort(list.files(args[1],pattern="\\.dcm$",recursive=TRUE,full.names=TRUE))
stopifnot(length(files)>0)
rows<-vector("list",length(files))
for(i in seq_along(files)) {
  f<-files[i];rel<-substring(f,nchar(args[1])+2)
  start<-proc.time()[3]
  result<-tryCatch({
    if(startsWith(rel,"prostate/")) {
      # Explicitly use standard PixelSpacing, retaining private discrepancies.
      x<-read_artemis_volume(f,spacing_source="pixel_spacing")
      z<-x$values;spacing<-x$spacing_mm
      nr<-dim(z)[2];nc<-dim(z)[1];nf<-dim(z)[3];channels<-1L
      order<-"column,row,slice";calibration<-x$provenance$geometry_source
      conflict<-any(abs(x$provenance$spacing_candidates$private-spacing)>1e-6)
      roi_mean<-mean(z);roi_n<-length(z);first_time<-last_time<-NA_real_
    } else {
      regs<-ultrasound_regions(f)
      spatial<-which(regs$spatial_format==1 & regs$units_x==3 & regs$units_y==3)
      x<-read_ultrasound(f,region=if(length(spatial)) spatial[1] else NULL,max_samples=1e8)
      z<-x$pixels;spacing<-c(x$spacing_mm,NA_real_)
      nr<-dim(z)[1];nc<-dim(z)[2];nf<-dim(z)[3];channels<-dim(z)[4]
      order<-"row,column,frame,channel";calibration<-if(is.null(x$calibration)) "unknown" else x$calibration
      conflict<-FALSE
      roi<-roi_rectangle(c(nr,nc),x$bounds)
      met<-roi_metrics(x,roi)
      roi_mean<-met$mean;roi_n<-met$n_pixels
      first_time<-if(is.null(x$times_s)) NA_real_ else x$times_s[1]
      last_time<-if(is.null(x$times_s)) NA_real_ else tail(x$times_s,1)
    }
    # All selected external objects are eight-bit display pixels.
    bytes<-as.raw(round(as.vector(z)*255))
    data.frame(file=rel,status="passed",rows=nr,columns=nc,frames=nf,channels=channels,
      samples=length(bytes),array_order=order,pixel_sha256=digest::digest(bytes,algo="sha256",serialize=FALSE),
      source_sha256=digest::digest(file=f,algo="sha256"),spacing_x_mm=spacing[1],spacing_y_mm=spacing[2],
      spacing_z_mm=spacing[3],calibration=calibration,spacing_conflict=conflict,
      roi_pixels=roi_n,roi_display_mean=roi_mean,first_time_s=first_time,last_time_s=last_time,
      elapsed_s=unname(proc.time()[3]-start),error="")
  },error=function(e) data.frame(file=rel,status="failed",error=conditionMessage(e)))
  rows[[i]]<-result
  message(i,"/",length(files)," ",rel," ",result$status)
  rm(list=intersect(c("x","z","bytes"),ls()));gc()
}
cols<-unique(unlist(lapply(rows,names)))
rows<-lapply(rows,function(r) {for(n in setdiff(cols,names(r))) r[[n]]<-NA;r[cols]})
out<-do.call(rbind,rows)
utils::write.csv(out,file.path(args[2],"dicom-r-results.csv"),row.names=FALSE)
writeLines(capture.output(sessionInfo()),file.path(args[2],"r-session.txt"))
stopifnot(all(out$status=="passed"))
