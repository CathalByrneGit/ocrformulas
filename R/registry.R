catalogue <- function() getOption("ocrformulas.catalogue",
  system.file("formulas", package = "ocrformulas", mustWork = TRUE))

matches <- function(x, pattern) {
  is.character(x) && length(x) == 1 && !is.na(x) && grepl(pattern, x, perl = TRUE)
}

fields <- function(x, keys, optional=character()) {
  stopifnot(is.list(x), !anyDuplicated(names(x)), all(keys %in% names(x)),
            all(names(x) %in% c(keys, optional)))
}

pipelines <- c("rel2-lines-v1","paddle-ctc-v1","paddle-page-v1","pleias-printed-v1",
               "pleias-math-v1","pleias-hw-v1","pleias-linenet-v1","pleias-auto-v1")

text1 <- function(x) is.character(x) && length(x)==1 && !is.na(x) && nzchar(x)

ocr_validate <- function(path) {
  f <- jsonlite::fromJSON(paste(readLines(path, warn = FALSE), collapse = "\n"),
                          simplifyVector = FALSE)
  fields(f, c("schema","id","version","license","repository","revision",
              "pipeline","artifacts","presets"), if (identical(f$schema, 2L)) "display")
  stopifnot(identical(f$schema, 1L) || identical(f$schema, 2L),
            matches(f$id, "^[a-z][a-z0-9-]*\\z"),
            matches(f$version, "^[0-9]+[.][0-9]+[.][0-9]+\\z"),
            matches(f$license, "^[A-Za-z0-9.+-]+\\z"),
            matches(f$repository, "^[a-zA-Z0-9_-]+/[a-zA-Z0-9_-]+\\z"),
            matches(f$revision, "^[a-f0-9]{40}\\z"),
            is.character(f$pipeline), length(f$pipeline)==1, f$pipeline %in% pipelines)
  if (!is.null(f$display)) {
    fields(f$display, "family", c("variant","languages","note"))
    stopifnot(all(vapply(f$display, text1, logical(1))))
  }
  if (f$pipeline %in% c("pleias-printed-v1","pleias-math-v1","pleias-hw-v1","pleias-linenet-v1","pleias-auto-v1")) {
    filename <- switch(f$pipeline, "pleias-printed-v1"="pleias-printed.json",
                       "pleias-math-v1"="pleias-math-line.json",
                       "pleias-hw-v1"="pleias-handwriting-line.json",
                       "pleias-linenet-v1"="pleias-handwriting.json",
                       "pleias-auto-v1"="pleias-auto.json")
    pinned <- jsonlite::read_json(system.file("formulas",filename,
                                             package="ocrformulas",mustWork=TRUE))
    # The native loader follows filenames from the upstream manifest.
    stopifnot(identical(f$revision,pinned$revision),identical(f$repository,pinned$repository))
    fields(f$artifacts,names(pinned$artifacts))
    for (key in names(pinned$artifacts)) {
      stopifnot(identical(f$artifacts[[key]]$path,pinned$artifacts[[key]]$path),
                identical(f$artifacts[[key]]$sha256,pinned$artifacts[[key]]$sha256))
    }
  } else fields(f$artifacts, c("network",if (f$pipeline=="rel2-lines-v1") "glyphs" else "config",if (f$pipeline=="paddle-page-v1") "detector"))
  for (role in names(f$artifacts)) {
    a <- f$artifacts[[role]]
    fields(a, c("path","sha256",if(role=="detector") c("repository","revision")),
           if (identical(f$schema, 2L)) "size")
    if (!is.null(a$size)) stopifnot(is.numeric(a$size), length(a$size)==1,
                                    a$size>=1, a$size==round(a$size))
    if (role=="detector") stopifnot(matches(a$repository,"^[a-zA-Z0-9_-]+/[a-zA-Z0-9_-]+\\z"),
                                   matches(a$revision,"^[a-f0-9]{40}\\z"))
    stopifnot(matches(a$path, "^([A-Za-z0-9_-]+/)*[A-Za-z0-9_-]+[.](onnx|npy|yml|json|txt)\\z"),
              matches(a$sha256, "^[a-f0-9]{64}\\z"))
  }
  stopifnot("default" %in% names(f$presets), !anyDuplicated(names(f$presets)))
  stopifnot(all(vapply(names(f$presets), matches, logical(1), pattern="^[a-z][a-z0-9-]*\\z")))
  for (p in f$presets) {
    fields(p, "threshold")
    stopifnot(is.numeric(p$threshold), length(p$threshold)==1,
              p$threshold > 0, p$threshold < 1)
  }
  invisible(f)
}

ocr_info <- function(model = "pleias-tables") {
  stopifnot(matches(model, "^[a-z][a-z0-9-]*\\z"))
  f <- ocr_validate(file.path(catalogue(), paste0(model, ".json")))
  stopifnot(identical(f$id, model))
  f
}

# Formulas whose pipeline this package does not implement are left out.
ocr_models <- function() {
  ids <- sub("[.]json$", "", list.files(catalogue(), "[.]json$"))
  runnable <- vapply(ids, function(id) {
    p <- jsonlite::read_json(file.path(catalogue(), paste0(id, ".json")))$pipeline
    is.character(p) && length(p)==1 && p %in% pipelines
  }, logical(1))
  do.call(rbind, lapply(ids[runnable], function(id) {
    f <- ocr_info(id)
    d <- f$display
    name <- if (is.null(d)) id else paste(c(d$family, d$variant), collapse=" \u00b7 ")
    data.frame(model=id, name=name, version=f$version, pipeline=f$pipeline,
               presets=paste(names(f$presets), collapse=", "))
  }))
}

ocr_install <- function(model = "pleias-tables", offline = FALSE) {
  fetch(ocr_info(model), offline)
}

fetch <- function(f, offline) {
  root <- getOption("ocrformulas.cache", tools::R_user_dir("ocrformulas", "cache"))
  dir.create(root, recursive=TRUE, showWarnings=FALSE)
  vapply(f$artifacts, function(a) {
    dest <- file.path(root, paste0(a$sha256, ".", tools::file_ext(a$path)))
    valid <- function(p) file.exists(p) &&
      (is.null(a$size) || file.size(p)==a$size) &&
      identical(digest::digest(file=p, algo="sha256"), a$sha256)
    if (!valid(dest)) {
      if (offline) stop("Missing or corrupt cached file: ", a$path)
      tmp <- tempfile(tmpdir=root)
      on.exit(unlink(tmp))
      url <- paste("https://huggingface.co", if(is.null(a$repository)) f$repository else a$repository, "resolve",
                   if(is.null(a$revision)) f$revision else a$revision, a$path, sep="/")
      utils::download.file(url, tmp, mode="wb")
      if (!valid(tmp)) stop("Checksum mismatch: ", a$path)
      if (!file.rename(tmp, dest) && !valid(dest)) stop("Cannot cache ", a$path)
    }
    dest
  }, character(1))
}
