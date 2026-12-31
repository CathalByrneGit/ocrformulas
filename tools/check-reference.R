# Check the rendered package site after litedown's cleanup step.
index <- readLines("site/manual.html", warn = FALSE)
exports <- getNamespaceExports("ocrformulas")
stopifnot(length(exports) > 0L)
for (fn in exports) {
  path <- paste0("manual/", chartr("_", "-", fn), ".html")
  if (!any(grepl(paste0('href="', path, '"'), index, fixed = TRUE)))
    stop("Missing reference link for ", fn)
  page <- readLines(file.path("site", path), warn = FALSE)
  required <- c(paste0(fn, "("), ">Usage<", ">Value<", ">Examples<")
  if (length(formals(getExportedValue("ocrformulas", fn))))
    required <- c(required, ">Arguments<")
  for (part in required)
    if (!any(grepl(part, page, fixed = TRUE))) stop(path, " is missing ", part)
}
message("Checked ", length(exports), " function reference pages")
