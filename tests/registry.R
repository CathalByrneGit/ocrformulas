library(ocrformulas)
stopifnot("pleias-tables" %in% ocr_models()$model)
fails <- function(expr) inherits(try(expr,silent=TRUE),"try-error")
stopifnot(fails(ocr_info("../bad")))
options(ocrformulas.cache=tempfile())
stopifnot(fails(ocr_install(offline=TRUE)))
bad <- ocr_info()
bad$artifacts$network$path <- "../bad.onnx"
tmp <- tempfile()
jsonlite::write_json(bad,tmp,auto_unbox=TRUE)
stopifnot(fails(ocr_validate(tmp)))
bad <- ocr_info()
bad$command <- "unsupported"
jsonlite::write_json(bad,tmp,auto_unbox=TRUE)
stopifnot(fails(ocr_validate(tmp)))

# Every bundled formula R can run validates and is listed, with its display
# name; only the two that need OCRKit's Go engine are left out.
ids <- sub("[.]json$","",list.files(system.file("formulas",package="ocrformulas"),"[.]json$"))
listed <- ocr_models()
stopifnot(setequal(listed$model, setdiff(ids, c("pleias-printed","pleias-auto"))))
stopifnot(listed$name[listed$model=="ppocr-v3-english"]=="PaddleOCR v3 \u00b7 English")

# Schema 2: display and size are allowed only in their places.
two <- ocr_info("ppocr-v3-english")
write <- function(x) { jsonlite::write_json(x,tmp,auto_unbox=TRUE,digits=NA); tmp }
stopifnot(!fails(ocr_validate(write(two))))
bad <- two; bad$display$colour <- "red"
stopifnot(fails(ocr_validate(write(bad))))
bad <- two; bad$display$family <- ""
stopifnot(fails(ocr_validate(write(bad))))
bad <- two; bad$artifacts$network$size <- -1
stopifnot(fails(ocr_validate(write(bad))))
bad <- two; bad$schema <- 1L
stopifnot(fails(ocr_validate(write(bad))))
bad <- two; bad$schema <- 3L; bad$display <- NULL
stopifnot(fails(ocr_validate(write(bad))))

# A catalogue may hold pipelines this package cannot run: they are left out
# of the list, and loading one fails.
dir <- tempfile(); dir.create(dir)
invisible(file.copy(system.file("formulas","ppocr-v3-english.json",package="ocrformulas"),dir))
other <- two; other$id <- "future-model"; other$pipeline <- "future-pipeline-v1"
jsonlite::write_json(other,file.path(dir,"future-model.json"),auto_unbox=TRUE,digits=NA)
old <- options(ocrformulas.catalogue=dir)
stopifnot(identical(ocr_models()$model,"ppocr-v3-english"), fails(ocr_info("future-model")))
options(old)

# Character lists: .txt lines are classes as written; flags are one class.
txt <- tempfile(fileext=".txt")
writeBin(charToRaw(enc2utf8("a\r\n \r\n\U0001F1E9\U0001F1EA\n'\n")),txt)
stopifnot(identical(ocrformulas:::paddle_chars(txt),c("a"," ","\U0001F1E9\U0001F1EA","'")))
