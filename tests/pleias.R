library(ocrformulas)
parts <- list("<pad>","<bos>","<eos>","<unk>","$","\\alpha","x","\\cont")
stopifnot(ocrformulas:::math_text(c(7,4,5,6,4),parts)=="$\\alpha x$")
for (m in c("pleias-math-line","pleias-handwriting-line")) {
  stopifnot(inherits(try(ocr_read(matrix(1,12,30),m,offline=TRUE),silent=TRUE),"try-error"))
}
# The printed and automatic Pleias profiles need OCRKit's Go engine, which
# this package does not use: they stay in the catalogue but are not offered.
for (m in c("pleias-printed","pleias-auto")) {
  stopifnot(file.exists(system.file("formulas",paste0(m,".json"),package="ocrformulas")),
            !m %in% ocr_models()$model,
            inherits(try(ocr_info(m),silent=TRUE),"try-error"))
}
stopifnot(!exists("ocr_build_pleias", asNamespace("ocrformulas")))
# An external formula can select compatible weights and configuration.
f <- ocr_info("pleias-math-line")
tmp <- tempfile(fileext = ".json")
f$id <- "custom-equations"
f$artifacts[[1]]$sha256 <- strrep("a", 64)
jsonlite::write_json(f, tmp, auto_unbox = TRUE)
stopifnot(identical(ocr_info(tmp), f))
f$artifacts[[1]] <- NULL
jsonlite::write_json(f, tmp, auto_unbox = TRUE)
stopifnot(inherits(try(ocr_info(tmp), silent = TRUE), "try-error"))
