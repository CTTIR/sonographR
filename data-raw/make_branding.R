# Native vector artwork using the CTTIR clinical family palette.
# No patient imagery or external artwork is used.
dir.create("man/figures",showWarnings=FALSE,recursive=TRUE)
draw_logo<-function(dark=FALSE,label=TRUE) {
  bg<-if(dark) "#352A24" else "#F9EADF";ink<-if(dark) "#F4F8FC" else "#212121"
  grid::grid.newpage()
  # Match the regular pointy-top hex and 2% inset used by the package family.
  # Equal relative extents require a physical canvas ratio of sqrt(3) / 2.
  hex<-rbind(c(.5,.98),c(.98,.74),c(.98,.26),c(.5,.02),c(.02,.26),c(.02,.74))
  grid::grid.polygon(hex[,1],hex[,2],gp=grid::gpar(fill=bg,col="#D55E00",lwd=6,linejoin="round"))
  t<-seq(-pi/3,pi/3,length.out=80)
  fanx<-c(.5,.5+.36*sin(t),.5);fany<-c(.78,.78-.38*cos(t),.78)
  grid::grid.polygon(fanx,fany,gp=grid::gpar(fill=if(dark) "#152D36" else "#254754",col=NA))
  for(r in c(.16,.24,.32)) grid::grid.lines(.5+r*sin(t),.78-r*cos(t),
    gp=grid::gpar(col=if(dark) "#7CA6A9" else "#C2D9D9",lwd=3))
  grid::grid.lines(c(.31,.38,.43,.48,.54,.60,.68),c(.50,.50,.56,.45,.53,.50,.50),
    gp=grid::gpar(col="#F5A66B",lwd=4,linejoin="round"))
  grid::grid.roundrect(.5,.79,width=.25,height=.07,r=grid::unit(.015,"npc"),
    gp=grid::gpar(fill=ink,col=NA))
  if(label) grid::grid.text("sonographR",.5,.23,
    gp=grid::gpar(col=ink,fontfamily="JetBrains Mono",fontface="bold",fontsize=29))
}
canvas_ratio<-2/sqrt(3)
for(dark in c(FALSE,TRUE)) {
  stem<-if(dark) "logo-with-name-dark" else "logo-with-name"
  grDevices::svg(paste0("man/figures/",stem,".svg"),width=6,height=6*canvas_ratio,bg="transparent")
  draw_logo(dark);grDevices::dev.off()
  grDevices::png(paste0("man/figures/",stem,".png"),width=800,height=round(800*canvas_ratio),res=133.33,type="cairo",bg="transparent")
  draw_logo(dark);grDevices::dev.off()
}
file.copy("man/figures/logo-with-name.png","man/figures/logo.png",overwrite=TRUE)
file.copy("man/figures/logo-with-name.svg","man/figures/logo.svg",overwrite=TRUE)
file.copy("man/figures/logo-with-name-dark.svg","man/figures/logo-dark.svg",overwrite=TRUE)
