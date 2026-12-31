# Run from the package root with the sibling catalogue checked out.
library(ocrformulas)
root <- "../ocr-formulas"
options(ocrformulas.catalogue=file.path(root,"formulas"))
# External catalogues may add formulas and include unsupported pipelines.
runnable <- ocr_models()$model
for (file in list.files("inst/formulas", "[.]json$")) {
  path <- file.path(getOption("ocrformulas.catalogue"),file)
  stopifnot(identical(tools::md5sum(path)[[1]],
                      tools::md5sum(file.path("inst/formulas",file))[[1]]))
  if (sub("[.]json$", "", file) %in% runnable) ocr_validate(path)
}
m <- ocrformulas:::load_rel2(ocr_install(offline=TRUE))
paths <- file.path(root,"fixtures",c("borderless.json","multiline.json","spanning.json","two.json"))
for (path in paths) {
  d <- jsonlite::read_json(path,simplifyVector=TRUE)
  x <- data.frame(text=d$lines$text,do.call(rbind,d$lines$bbox))[d$order+1,]
  names(x) <- c("text","x0","y0","x1","y1")
  a <- ocrformulas:::features(x,d$width,d$height,m$glyph)
  stopifnot(max(abs(a$ge-d$ge))<1e-6,max(abs(a$f[,1:18]-d$feats[,1:18]))<1e-6)
  b <- ocrformulas:::infer(m$net,d$feats,d$ge)
  stopifnot(setequal(names(b),names(d$out)))
  delta <- max(vapply(names(b),function(k) max(abs(b[[k]]-d$out[[k]])),numeric(1)))
  stopifnot(delta<0.001)
  ref <- ocrformulas:::decode(x,b,0.5)
  actual <- ocr_tables(ocr_read(x,width=d$width,height=d$height,offline=TRUE))
  stopifnot(length(ref)==nrow(d$tables),length(actual)==length(ref))
  for (j in seq_along(ref)) {
    keys <- c("line","row","column")
    stopifnot(identical(actual[[j]][keys],ref[[j]][keys]))
    if (basename(path)=="spanning.json") {
      cells <- d$tables$result$cells[[j]]
      t <- actual[[j]]
      k <- match(t$line-1L,unlist(cells$lines))
      stopifnot(!anyNA(k),all(t$row_span==cells$row_span[k]),
                all(t$column_span==cells$col_span[k]))
    }
    t <- ref[[j]]
    ids <- as.character(t$line-1)
    expected <- function(key) as.integer(d$tables[[key]][j,ids])
    stopifnot(all(t$line==d$tables$idx[[j]]+1),
              all(t$row==expected("rowg")+1), all(t$column==expected("colg")+1),
              all(t$colspan_class==expected("cspan")), all(t$rowspan_class==expected("rspan")),
              all(t$cell==d$cellg[t$line]+1), all(t$header==(d$cls[t$line]==9)))
  }
  cat(basename(path),"max error",delta,"tables",length(actual),
      "text-only matches reference groups",
      identical(lapply(actual,function(t)t[,c("line","row","column")]),
                lapply(ref,function(t)t[,c("line","row","column")])),"\n")
}
id <- "ppocr-v5-english-line"
chars <- ocrformulas:::paddle_chars(ocr_install(id,offline=TRUE)[["config"]])
stopifnot(length(chars)==436,all(c(letters,LETTERS,".","'") %in% chars))
line <- ocr_read(file.path(root,"fixtures/line.png"),id,offline=TRUE)
stopifnot(line$text=="Invoice 12345")
cat(line$text,line$confidence,"\n")
math <- ocr_read(file.path(root,"fixtures/pleias/math.png"),"pleias-math-line",offline=TRUE)
target <- jsonlite::read_json(file.path(root,"fixtures/pleias/math.json"))
stopifnot(identical(math$text,target$text),abs(math$confidence-target$confidence)<1e-5)
cat(math$text,math$confidence,"\n")
root <- "../ocr-formulas/fixtures/invoices"
expected <- jsonlite::read_json(file.path(root,"expected.json"),simplifyVector=TRUE)
id <- "ppocr-v5-english"
check_page <- function(p,name) {
  lines <- p$lines
  stopifnot(all(lines$x0>=0),all(lines$x1<=p$width),all(lines$y0>=0),
            all(lines$y1<=p$height),all(lines$x0<lines$x1),all(lines$y0<lines$y1))
  targets <- expected[[name]]
  ok <- vapply(targets,function(s) any(grepl(s,lines$text,fixed=TRUE)),logical(1))
  cat(name,sum(ok),"/",length(ok),"misses",targets[!ok],"\n")
  stopifnot(all(ok))
}
for (name in names(expected)) {
  doc <- ocr_read(file.path(root,name),id,offline=TRUE)
  check_page(doc$pages[[1]],name)
}
scan <- tempfile(fileext=".pdf")
first <- png::readPNG(file.path(root,names(expected)[1]))
grDevices::pdf(scan,width=ncol(first)/150,height=nrow(first)/150)
for (name in names(expected)) {
  grid::grid.newpage()
  grid::grid.raster(png::readPNG(file.path(root,name)),width=1,height=1,interpolate=FALSE)
}
grDevices::dev.off()
stopifnot(all(!nzchar(trimws(pdftools::pdf_text(scan)))))
doc <- ocr_read(scan,id,pages=2:1,offline=TRUE)
for (j in 1:2) {
  stopifnot(doc$pages[[j]]$page==3-j)
  check_page(doc$pages[[j]],names(expected)[3-j])
}
unlink(scan)
