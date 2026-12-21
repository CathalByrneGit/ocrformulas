.libPaths(c(Sys.getenv("PARITY_LIB"), .libPaths()))
library(ocrformulas)
args <- commandArgs(TRUE)
model <- args[1]
out <- list()
for (img in args[-1]) {
  d <- ocr_read(img, model)$pages[[1]]$lines
  d$file <- basename(img)
  out[[img]] <- d
}
d <- do.call(rbind, out)
write.table(data.frame(file=d$file, x0=d$x0, y0=d$y0, x1=d$x1, y1=d$y1,
  conf=sprintf("%.17g", d$confidence), text=d$text), sep="\t", quote=FALSE, row.names=FALSE,
  file=paste0("r-", model, ".tsv"), fileEncoding="UTF-8")
