library(ocrformulas)
f <- ocr_info("ppocr-v5-english-line")
f$schema <- 3L
f$pipeline <- "recipe-v1"
f$steps <- list(list(op="pack-nchw",channels="bgr",scale=2,offset=-1,min_width=320L),
                list(op="onnx-single",model="network"),
                list(op="ctc-greedy",dictionary="config",append_space=TRUE))
path <- tempfile(fileext=".json")
valid <- function(x) {
  jsonlite::write_json(x,path,auto_unbox=TRUE)
  !inherits(try(ocr_validate(path),silent=TRUE),"try-error")
}
stopifnot(valid(f))
bad <- f; bad$steps <- rev(f$steps)
stopifnot(!valid(bad))
bad <- f; bad$steps[[2]]$op <- "unknown"
stopifnot(!valid(bad))
bad <- f; bad$steps[[1]]$extra <- TRUE
stopifnot(!valid(bad))
bad <- f; bad$steps[[1]]$min_width <- 4097L
stopifnot(!valid(bad))
bad <- f; bad$steps <- f$steps[1:2]
stopifnot(!valid(bad))
bad <- f; bad$schema <- 2L
stopifnot(!valid(bad))
bad <- f; bad$pipeline <- "paddle-ctc-v1"
stopifnot(!valid(bad))
