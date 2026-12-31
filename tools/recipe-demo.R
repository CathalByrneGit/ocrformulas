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
compare("equation-line","pleias-math-line","pleias/math.png")
run <- function(input,name,...) ocr_read(input,file.path(root,"recipes",paste0(name,".json")),offline=TRUE,...)
for (image in c("invoice.png","nested.png")) {
  path <- file.path(root,"fixtures/invoices",image)
  page <- run(path,"english-page")
  ref <- ocr_read(path,"ppocr-v5-english",offline=TRUE)
  stopifnot(isTRUE(all.equal(page$pages,ref$pages,tolerance=1e-6)))
  message(image," matched page reference")
}
for (fixture in c("two","borderless","spanning","multiline")) {
  d <- jsonlite::read_json(file.path(root,"fixtures",paste0(fixture,".json")),simplifyVector=TRUE)
  x <- data.frame(text=d$lines$text,do.call(rbind,d$lines$bbox))
  names(x) <- c("text","x0","y0","x1","y1")
  a <- run(x,"table-layout",width=d$width,height=d$height)
  b <- ocr_read(x,width=d$width,height=d$height,offline=TRUE)
  stopifnot(identical(a$pages,b$pages))
  message(fixture," matched table reference")
}
