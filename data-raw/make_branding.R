# Native vector artwork using the CTTIR clinical family palette.
# No patient imagery or external artwork is used.
dir.create("man/figures",showWarnings=FALSE,recursive=TRUE)
draw_logo<-function(dark=FALSE,label=TRUE) {
  bg<-if(dark) "#352A24" else "#F9EADF";ink<-if(dark) "#F4F8FC" else "#212121"
  grid::grid.newpage()
  hex<-rbind(c(.5,.97),c(.92,.735),c(.92,.265),c(.5,.03),c(.08,.265),c(.08,.735))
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
for(dark in c(FALSE,TRUE)) {
  stem<-if(dark) "logo-with-name-dark" else "logo-with-name"
  grDevices::svg(paste0("man/figures/",stem,".svg"),width=6,height=6.9,bg="transparent")
  draw_logo(dark);grDevices::dev.off()
  grDevices::png(paste0("man/figures/",stem,".png"),width=800,height=920,res=133.33,type="cairo",bg="transparent")
  draw_logo(dark);grDevices::dev.off()
}
file.copy("man/figures/logo-with-name.png","man/figures/logo.png",overwrite=TRUE)
