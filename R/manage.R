ocr_cache_info <- function(model="pleias-tables") {
  f <- ocr_info(model)
  root <- getOption("ocrformulas.cache",tools::R_user_dir("ocrformulas","cache"))
  do.call(rbind,lapply(names(f$artifacts),function(role) {
    a <- f$artifacts[[role]]
    path <- file.path(root,paste0(a$sha256,".",tools::file_ext(a$path)))
    size <- file.size(path)
    ok <- file.exists(path) && (is.null(a$size) || size==a$size) &&
      identical(digest::digest(file=path,algo="sha256"),a$sha256)
    data.frame(role=role,path=path,bytes=size,valid=ok)
  }))
}

ocr_unload <- function() {
  keys <- ls(sessions,all.names=TRUE)
  rm(list=keys,envir=sessions)
  invisible(length(keys))
}
