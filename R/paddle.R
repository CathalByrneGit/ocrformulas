# One horizontal line, RGB in [0,1] -> BGR NCHW, blank-first CTC.
rgb_input <- function(input) {
  if (is.character(input)) {
    if (!requireNamespace("png",quietly=TRUE)) stop("Install png for PNG files")
    input <- png::readPNG(input)
  }
  stopifnot(is.numeric(input),all(is.finite(input)),min(input)>=0,max(input)<=1)
  if (is.matrix(input)) input <- array(input,c(dim(input),3))
  stopifnot(length(dim(input))==3,dim(input)[3] %in% 2:4)
  if (dim(input)[3] %in% c(2,4)) {
    alpha <- input[,,dim(input)[3]]
    rgb <- if (dim(input)[3]==2) array(input[,,1],c(dim(input)[1:2],3)) else input[,,1:3]
    input <- 1-(1-rgb)*as.numeric(alpha)
  }
  input
}

read_line <- function(input,f,preset,offline,paths=fetch(f,offline)) {
  input <- rgb_input(input)
  w <- ceiling(ncol(input)*48/nrow(input))
  if (w>3200) stop("Split long lines into shorter crops")
  sample_at <- function(n,k) floor((seq_len(k)-0.5)*n/k)+1
  resized <- input[sample_at(nrow(input),48),sample_at(ncol(input),w),3:1,drop=FALSE]
  x <- array(0,c(1,3,48,max(320,w)))
  x[1,,,seq_len(w)] <- aperm(resized*2-1,c(3,1,2))
  key <- paths[["network"]]
  if (is.null(sessions[[key]])) sessions[[key]] <- onnxr::onnx_model(key)
  alphabet <- c("",paddle_chars(paths[["config"]])," ")
  probs <- onnxr::onnx_run(sessions[[key]],x,simplify=TRUE)[1,,]
  stopifnot(ncol(probs)==length(alphabet))
  ids <- max.col(probs,"first")
  keep <- which(ids!=1 & c(TRUE,diff(ids)!=0))
  score <- if (length(keep)) mean(probs[cbind(keep,ids[keep])]) else 0
  list(text=paste0(alphabet[ids[keep]],collapse=""),confidence=score,
       review=score<f$presets[[preset]]$threshold,formula=f,preset=preset)
}

# Read only the final single-character list. YAML 1.1 converts n/y to booleans.
paddle_chars <- function(path) {
  lines <- readLines(path, encoding="UTF-8",warn=FALSE)
  start <- which(trimws(lines)=="character_dict:")
  stopifnot(length(start)==1,start<length(lines))
  values <- lines[seq.int(start+1,length(lines))]
  stopifnot(all(startsWith(values,"  - ")))
  chars <- substring(values,5)
  chars <- sub("^'(.*)'$","\\1",chars)
  chars[chars=="''"] <- "'"
  stopifnot(all(nchar(chars)==1))
  chars
}
