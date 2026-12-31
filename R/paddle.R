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
    rgb <- if (dim(input)[3]==2) array(input[,,1],c(dim(input)[1:2],3)) else input[,,1:3,drop=FALSE]
    input <- 1-(1-rgb)*as.numeric(alpha)
  }
  input
}

read_line <- function(input,f,preset,offline,paths=fetch(f,offline)) {
  paddle_batch(list(input),f,preset,paths)[[1]]
}

paddle_tensor <- function(input) {
  input <- rgb_input(input)
  w <- ceiling(ncol(input)*48/nrow(input))
  if (w>3200) stop("Split long lines into shorter crops")
  sample_at <- function(n,k) floor((seq_len(k)-0.5)*n/k)+1
  resized <- input[sample_at(nrow(input),48),sample_at(ncol(input),w),3:1,drop=FALSE]
  x <- array(0,c(1,3,48,max(320,w)))
  x[1,,,seq_len(w)] <- aperm(resized*2-1,c(3,1,2))
  x
}

# Equal-width groups preserve the padding used in single-line inference.
paddle_batch <- function(inputs,f,preset,paths) {
  tensors <- lapply(inputs,paddle_tensor)
  widths <- vapply(tensors,function(x) dim(x)[4],integer(1))
  key <- paths[["network"]]
  if (is.null(sessions[[key]])) sessions[[key]] <- onnxr::onnx_model(key)
  alphabet <- paddle_alphabet(paths[["config"]])
  results <- vector("list",length(inputs))
  for (idx in split(seq_along(inputs),widths)) {
    n <- length(idx)
    x <- array(0,c(n,3,48,widths[idx[1]]))
    for (j in seq_len(n)) x[j,,,] <- tensors[[idx[j]]]
    out <- onnxr::onnx_run(sessions[[key]],x,simplify=TRUE)
    stopifnot(length(dim(out))==3,dim(out)[1]==n)
    for (j in seq_len(n)) {
      z <- ctc_result(matrix(out[j,,,drop=FALSE],nrow=dim(out)[2]),alphabet)
      results[[idx[j]]] <- c(z,list(review=z$confidence<f$presets[[preset]]$threshold,
                                    formula=f,preset=preset))
    }
  }
  results
}

ctc_result <- function(probs,alphabet) {
  stopifnot(ncol(probs)==length(alphabet))
  ids <- max.col(probs,"first")
  keep <- which(ids!=1 & c(TRUE,diff(ids)!=0))
  score <- if (length(keep)) mean(probs[cbind(keep,ids[keep])]) else 0
  list(text=paste0(alphabet[ids[keep]],collapse=""),confidence=score)
}

# The classes of a PaddleOCR character list: a dictionary .txt (one class
# per line, kept as written) or the character_dict of an inference.yml.
# A class may be several code points, such as a flag emoji.
paddle_chars <- function(path) {
  if (grepl("[.]txt$",path)) {
    text <- rawToChar(readBin(path,"raw",file.size(path)))
    Encoding(text) <- "UTF-8"
    chars <- gsub("\r","",strsplit(sub("\n$","",text),"\n",fixed=FALSE)[[1]])
    stopifnot(length(chars)>0,all(nchar(chars)>=1))
    return(chars)
  }
  # Read only the final single-character list. YAML 1.1 converts n/y to booleans.
  lines <- readLines(path, encoding="UTF-8",warn=FALSE)
  start <- which(trimws(lines)=="character_dict:")
  stopifnot(length(start)==1,start<length(lines))
  values <- lines[seq.int(start+1,length(lines))]
  stopifnot(all(startsWith(values,"  - ")))
  chars <- substring(values,5)
  chars <- sub("^'(.*)'$","\\1",chars)
  chars[chars=="''"] <- "'"
  stopifnot(all(nchar(chars)>=1))
  chars
}

# fetch() supplies immutable, checksum-addressed dictionary paths.
paddle_alphabet <- function(path) {
  key <- paste0("alphabet:",path)
  if (is.null(sessions[[key]]))
    sessions[[key]] <- c("",paddle_chars(path)," ")
  sessions[[key]]
}
