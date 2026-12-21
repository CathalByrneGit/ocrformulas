# A test-only stand-in for onnxr: ONNXR_SHIM_LIB names the goonnx library.
.shim <- function() {
  if (!is.loaded("shim_run", PACKAGE = "libshim")) dyn.load(Sys.getenv("ONNXR_SHIM_LIB"))
}
onnx_model <- function(path) normalizePath(path)
onnx_run <- function(model, x, ..., simplify = FALSE) {
  if (length(list(...))) stop("shim: one input only")
  .shim()
  d <- dim(x)
  r <- .C("shim_run", model, as.double(aperm(x)), as.integer(d), length(d),
          outlen = integer(1), outnd = integer(1), outdims = integer(8), ok = integer(1), PACKAGE = "libshim")
  if (!r$ok) stop("shim: run failed")
  od <- r$outdims[seq_len(r$outnd)]
  v <- .C("shim_get", out = double(r$outlen), PACKAGE = "libshim")$out
  a <- aperm(array(v, rev(od)))
  if (simplify) a else list(a)
}
