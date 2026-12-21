# From the package root, after caching the Pleias line and LineNet models.
library(ocrformulas)
root <- "../ocr-formulas/fixtures"
ref <- file.path(root,"pleias")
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
