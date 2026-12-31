# Warm CPU timing and parity on cached English invoice fixtures.
library(ocrformulas)
root <- "../ocr-formulas/fixtures/invoices"
targets <- jsonlite::read_json(file.path(root,"expected.json"),simplifyVector=TRUE)
read <- function(name,n) ocr_read(file.path(root,name),"ppocr-v5-english",
                                  offline=TRUE,batch_size=n)$pages[[1]]$lines
invisible(read(names(targets)[1],1))
for (name in names(targets)) {
  for (n in c(1L,8L)) {
    elapsed <- system.time(lines <- read(name,n))[["elapsed"]]
    if (n==1L) baseline <- lines
    found <- vapply(targets[[name]],function(t) any(grepl(t,lines$text,fixed=TRUE)),logical(1))
    delta <- max(abs(lines$confidence-baseline$confidence))
    stopifnot(all(found),identical(lines$text,baseline$text),delta<1e-4)
    cat(name,"batch",n,"seconds",elapsed,"lines",nrow(lines),"targets",sum(found),
        "max confidence change",delta,"\n")
  }
}
