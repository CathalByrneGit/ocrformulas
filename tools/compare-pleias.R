# From the package root, after building the binding and caching the models.
library(ocrformulas)
root <- "../ocr-formulas/fixtures"
ref <- file.path(root,"pleias")
inputs <- c(file.path(root,"line.png"),list.files(file.path(root,"invoices"),"[.]png$",full.names=TRUE))
canonical <- function(x) {
  if (!is.list(x)) return(x)
  if (!is.null(names(x))) x <- x[order(names(x))]
  lapply(x,canonical)
}
compare_page <- function(file,ref) {
  name <- tools::file_path_sans_ext(basename(file))
  p <- ocr_read(file,"pleias-printed",offline=TRUE)$pages[[1]]
  gold <- jsonlite::read_json(file.path(ref,paste0(name,".json")))
  matched <- c(markdown=identical(p$markdown,gold$markdown),
               elements=identical(canonical(p$elements),canonical(gold$elements)))
  cat(name,"markdown",matched[1],"elements",matched[2],"\n")
  if (name=="invoice") {
    tab <- p$tables[[1]]
    stopifnot(all(matched),nrow(tab)==12,all(tab$column %in% 1:4),
              any(tab$text=="Steel bracket"))
  }
  if (name=="line") stopifnot(all(matched))
  invisible(matched)
}
for (file in inputs) compare_page(file,ref)
for (id in c("math","hw")) {
  gold <- jsonlite::read_json(file.path(ref,paste0(id,".json")))
  model <- if(id=="hw") "pleias-handwriting-line" else "pleias-math-line"
  p <- ocr_read(file.path(ref,paste0(id,".png")),model,offline=TRUE)
  stopifnot(identical(p$text,gold$text),abs(p$confidence-gold$confidence)<1e-5)
  cat(model,p$text,p$confidence,"\n")
}
gold <- jsonlite::read_json(file.path(ref,"linenet.json"),simplifyVector=TRUE)$boxes
invoice <- file.path(root,"invoices","invoice.png")
d <- ocr_read(invoice,"pleias-handwriting",offline=TRUE)$pages[[1]]$lines
pred <- as.matrix(d[,c("x0","y0","x1","y1")])
delta <- apply(gold,1,function(row) apply(abs(sweep(pred,2,row)),1,max))
stopifnot(nrow(pred)==nrow(gold),all(colSums(delta<=3)==1),all(rowSums(delta<=3)==1))
cat("LineNet",nrow(pred),"regions, maximum edge difference",max(apply(delta,2,min)),"px\n")
p <- ocr_read(file.path(root,"invoices","nested.png"),"pleias-auto",offline=TRUE)$pages[[1]]
money <- which(p$lines$text=="Total: $183.40")
stopifnot(length(money)==1,p$lines$review[money],p$lines$specialist[money]=="math",
          !is.na(p$lines$alternative[money]))
