library(ocrformulas)
lines <- data.frame(text=c("Key","Price","Tea","2|3"),x0=c(1,60,1,60),y0=c(0,0,20,20),
                    x1=c(25,90,25,90),y1=c(10,10,30,30))
tab <- transform(lines,line=1:4,row=c(1,1,2,2),column=c(1,2,1,2),header=c(TRUE,TRUE,FALSE,FALSE))
p <- list(page=4L,width=100,height=100,lines=lines,tables=list(tab))
empty <- list(page=5L,width=100,height=100,lines=lines[0,],tables=list())
doc <- structure(list(formula=list(id="example"),pages=list(p,empty)),class="ocr_document")
stopifnot(identical(ocr_text(doc),c("Key\nPrice\nTea\n2|3","")),
          identical(ocr_text(doc,"columns")[1],"Key\nTea\nPrice\n2|3"),
          nrow(as.data.frame(doc))==4,nrow(ocr_tables(doc)[[1]])==4,
          ocr_tables(doc,"wide")[[1]][2,2]=="2|3",
          grepl("2&#124;3",ocr_markdown(doc),fixed=TRUE),
          jsonlite::validate(ocr_json(doc)))
path <- tempfile()
ocr_csv(doc,path)
stopifnot(nrow(read.csv(path))==4)
pdf(tempfile())
plot(doc)
plot(doc,2)
invisible(dev.off())
im <- array(1,c(200,300,3))
im[seq(20,160,20),30:270,] <- 0
turn <- ocrformulas:::turn_image
stopifnot(identical(turn(turn(im,90),270),im),
          abs(ocrformulas:::skew_angle(turn(im,3))+3)<=.5,
          ocrformulas:::skew_angle(im)==0)
options(ocrformulas.cache=tempfile())
stopifnot(!any(ocr_cache_info()$valid),ocr_unload()>=0)
