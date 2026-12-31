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
page <- ocr_info("ppocr-v5-english")
page$schema <- 3L; page$pipeline <- "recipe-v1"
page$steps <- list(list(op="detect-db",max_side=1280L),list(op="map-crops",steps=f$steps))
stopifnot(valid(page))
bad <- page; bad$steps[[2]]$steps <- page$steps
stopifnot(!valid(bad))
math <- ocr_info("pleias-math-line")
math$schema <- 3L; math$pipeline <- "recipe-v1"
math$steps <- list(list(op="encode-math1d"),list(op="greedy-kv",max_tokens=10L),
                   list(op="decode-math1d"))
stopifnot(valid(math))
bad <- math; bad$steps[[2]]$max_tokens <- 0L
stopifnot(!valid(bad))
layout <- ocr_info()
layout$schema <- 3L; layout$pipeline <- "recipe-v1"
layout$steps <- list(list(op="rel2-layout"),list(op="resolve-headers"))
stopifnot(valid(layout))
bad <- layout; bad$steps <- rev(layout$steps)
stopifnot(!valid(bad))
hybrid <- page
hybrid$steps <- c(list(list(op="prefer-embedded",min_chars=2L)),page$steps,
                  list(list(op="rel2-layout",threshold=.5),list(op="resolve-headers")))
for (role in c("layout","glyphs")) {
  art <- layout$artifacts[[if(role=="layout") "network" else role]]
  art$repository <- layout$repository
  art$revision <- layout$revision
  hybrid$artifacts[[role]] <- art
}
stopifnot(valid(hybrid))
bad <- hybrid; bad$artifacts$layout$revision <- NULL
stopifnot(!valid(bad))
bad <- hybrid; bad$steps[[1]]$min_chars <- 0L
stopifnot(!valid(bad))
bad <- hybrid; bad$steps[[4]]$threshold <- 2
stopifnot(!valid(bad))
