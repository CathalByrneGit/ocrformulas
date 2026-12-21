library(ocrformulas)
boxes <- ocrformulas:::db_boxes
m <- matrix(0,20,30)
stopifnot(length(boxes(m))==0)
m[1:5,1:5] <- m[1:5,9:13] <- m[15:20,26:30] <- 1
stopifnot(length(boxes(m))==3)
m[5:6,1:13] <- 1
stopifnot(length(boxes(m))==2)
m[15:20,26:30] <- 0.4
stopifnot(length(boxes(m))==1)
f <- ocr_info("ppocr-v5-english")
f$artifacts$detector$revision <- "main"
p <- tempfile()
jsonlite::write_json(f,p,auto_unbox=TRUE)
stopifnot(inherits(try(ocr_validate(p),silent=TRUE),"try-error"))
