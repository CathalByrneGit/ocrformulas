# Run offline from the package root with the sibling catalogue.
library(ocrformulas)
root <- "../ocr-formulas"
compare <- function(name,id,image) {
  path <- file.path(root,"fixtures",image)
  result <- ocr_read(path,file.path(root,"recipes",paste0(name,".json")),offline=TRUE)
  ref <- ocr_read(path,file.path(root,"formulas",paste0(id,".json")),offline=TRUE)
  keys <- c("text","confidence","review")
  stopifnot(isTRUE(all.equal(result[keys],ref[keys],tolerance=1e-6)))
  message(name," matched ",id)
}
compare("english-line","ppocr-v5-english-line","line.png")
compare("ink-line","myna-latin-greedy-line","myna-ink.png")
