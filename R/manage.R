#' Check model files in the local cache
#'
#' Check the size and SHA-256 of each artifact without downloading files.
#'
#' @param model A model ID from [ocr_models()] or the path to a local JSON
#'   formula.
#' @returns A data frame with role, local path, size in bytes and a logical
#'   valid flag. Missing files have an unknown size and a false valid flag.
#' @seealso [ocr_install()], [ocr_unload()]
#' @export
#' @examples
#' ocr_cache_info("pleias-tables")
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

#' Release cached model sessions
#'
#' Drop package references to loaded models and dictionaries. Files remain on
#' disk. R garbage collection determines when native memory is reclaimed.
#'
#' @returns The number of entries released, invisibly.
#' @seealso [ocr_cache_info()], [ocr_install()]
#' @export
#' @examples
#' \dontrun{
#' released <- ocr_unload()
#' print(released)
#' }
ocr_unload <- function() {
  keys <- ls(sessions,all.names=TRUE)
  rm(list=keys,envir=sessions)
  invisible(length(keys))
}
