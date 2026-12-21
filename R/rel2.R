# Adapted from OCRKit layout/pleias. See inst/OCRKIT-LICENSE.
sessions <- new.env(parent=emptyenv())

load_rel2 <- function(paths) {
  key <- paste(paths, collapse="|")
  if (is.null(sessions[[key]])) {
    con <- file(paths[["glyphs"]], "rb")
    on.exit(close(con))
    header <- readBin(con, "raw", 128)
    stopifnot(length(header)==128, identical(header[2:6], charToRaw("NUMPY")),
              startsWith(rawToChar(header[11:128]),
                "{'descr': '<f4', 'fortran_order': False, 'shape': (4096, 192),"))
    g <- readBin(con, "numeric", 4096*192, size=4, endian="little")
    stopifnot(length(g)==4096*192)
    net <- onnxr::onnx_model(paths[["network"]])
    sessions[[key]] <- list(net=net, glyph=matrix(g,4096,192,byrow=TRUE))
  }
  sessions[[key]]
}

features <- function(x, width, height, glyph) {
  s <- trimws(gsub("\037"," ",x$text))
  n <- pmax(1,nchar(s))
  h <- x$y1-x$y0
  w <- x$x1-x$x0
  count <- function(pattern) nchar(gsub(pattern,"",s,perl=TRUE))
  base <- cbind(x$x0/width,x$y0/height,x$x1/width,x$y1/height,
    (x$x0+x$x1)/2/width,(x$y0+x$y1)/2/height,
    log(pmax(1,h)/stats::median(h)),log(pmax(1,w)/pmax(1,h))/4,
    w/width,h/height*10,log(n)/5,count("\\P{Nd}")/n,
    grepl("^[-\u2022\u00b7*\u2013\u2014\u25aa\u25e6\u25cf\u25a1\u2610]",s), endsWith(s,"-"),grepl("[.!?]$|^$",s),
    grepl("^\\p{Lu}",s,perl=TRUE),endsWith(s,":"),count("\\P{Lu}")/n)
  ge <- t(vapply(s,function(word) {
    t <- paste0("^",tolower(enc2utf8(word)),"$")
    i <- seq_len(min(64,max(1,nchar(t)-2)))
    buckets <- vapply(substring(t,i,i+2),function(z) {
      hex <- digest::digest(charToRaw(enc2utf8(z)),algo="crc32",serialize=FALSE)
      strtoi(substr(hex,6,8),16L)+1L
    }, integer(1))
    colMeans(glyph[buckets,,drop=FALSE])
  },numeric(192)))
  # Text-only profile has no ruling-line or pixel measurements.
  list(f=cbind(base,matrix(0,nrow(x),16)),ge=ge)
}

infer <- function(net, f, ge) {
  n <- nrow(f)
  stopifnot(n>=1,n<=2048,ncol(f)==34,nrow(ge)==n,ncol(ge)==192)
  batch <- function(x) array(x,c(1,dim(x)))
  out <- onnxr::onnx_run(net, f=batch(f), ge=batch(ge),
                         rec_emb=array(0,c(1,n,192)), has_emb=matrix(0,1,n))
  lapply(out,function(x) array(x,dim(x)[-1]))
}

groups <- function(prob, idx, threshold) {
  members <- list()
  labels <- integer(nrow(prob))
  for (i in idx) {
    scores <- vapply(members,function(j) mean(prob[i,j]),numeric(1))
    k <- if (any(scores>threshold)) which.max(scores) else length(members)+1L
    if (k>length(members)) members[[k]] <- i else members[[k]] <- c(members[[k]],i)
    labels[i] <- k
  }
  labels
}

decode <- function(x, o, threshold) {
  n <- nrow(x)
  links <- o$same+t(o$same)>0
  component <- seq_len(n)
  for (i in seq_len(n)) {
    ids <- component[c(i,which(links[i,]))]
    if (any(ids!=ids[1])) component[component %in% ids] <- min(ids)
  }
  cls <- max.col(o$cls,"first")-1L
  row <- stats::plogis(o$row)
  col <- stats::plogis(o$col)
  sym <- function(a) (a+t(a))/2
  prob <- pmin(sym(row),sym(col),sym(stats::plogis(o$cell)))
  yx <- order(x$y0,x$x0)
  xy <- order(x$x0,x$y0)
  cell <- groups(prob,yx,threshold)
  tables <- list()
  for (id in unique(component[cls!=23])) {
    i <- which(component==id & cls!=23)
    types <- unique(cls[i])
    top <- types[which.max(tabulate(match(cls[i],types)))]
    if (!top %in% 8:9) next
    r <- groups(row,yx[yx %in% i],threshold)
    cgroup <- groups(col,xy[xy %in% i],threshold)
    tables[[length(tables)+1L]] <- data.frame(x[i,,drop=FALSE],line=i,
      row=r[i],column=cgroup[i],cell=cell[i],header=cls[i]==9,
      colspan_class=max.col(o$cspan,"first")[i]-1L,
      rowspan_class=max.col(o$rspan,"first")[i]-1L)
  }
  tables
}
