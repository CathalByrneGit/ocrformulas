hw_line <- function(input,f,preset,offline,paths=fetch(f,offline)) {
  img <- rgb_input(input)
  if (nrow(img)!=64 || ncol(img)>4096 || ncol(img)<8)
    stop("Supply a prepared 64-pixel high handwriting crop, width 8 to 4096")
  printed <- f$pipeline=="pleias-ctc-line-v1"
  key <- paths[[if (printed) "network" else "rec_hw_latin"]]
  session_key <- paste(c(f$pipeline,paths), collapse = "|")
  if (is.null(sessions[[session_key]])) {
    v <- jsonlite::read_json(paths[["vocabs"]],simplifyVector=TRUE)
    sessions[[session_key]] <- list(net=onnxr::onnx_model(key),chars=if (printed) v$base else v$hw_latin)
  }
  m <- sessions[[session_key]]
  w <- ncol(img)
  x <- array(0,c(1,1,64,4*ceiling(w/4)))
  x[1,1,,seq_len(w)] <- 1-round(255*(.299*img[,,1]+.587*img[,,2]+.114*img[,,3]))/255
  z <- onnxr::onnx_run(m$net,x,array(w,1))
  out <- character()
  score <- 0
  if (z$ln[1]>0) {
    logits <- matrix(z$lg[1,seq_len(z$ln[1]),,drop=FALSE],nrow=z$ln[1])
    ids <- max.col(logits,"first")
    maxima <- logits[cbind(seq_along(ids),ids)]
    score <- mean(1/rowSums(exp(logits-maxima)))
    for (id in ids[c(TRUE,diff(ids)!=0)]) {
      if (id==1L) next
      token <- if (id==2L) "" else m$chars[id-2L]
      if (length(out) && grepl("^\\\\[[:alpha:]]+$",out[length(out)]) &&
          grepl("^[[:alpha:]]",token)) out <- c(out," ")
      out <- c(out,token)
    }
  }
  list(text=trimws(paste(out,collapse="")),confidence=score,
       review=score<f$presets[[preset]]$threshold,formula=f,preset=preset)
}

# Linear interpolation at pixel centres, replicating edges.
hw_resize <- function(x,height,width) {
  resize_rows <- function(a,n) {
    u <- pmin(nrow(a),pmax(1,(seq_len(n)-0.5)*nrow(a)/n+0.5))
    w <- u-floor(u)
    a[floor(u),,drop=FALSE]*(1-w)+a[ceiling(u),,drop=FALSE]*w
  }
  round(t(resize_rows(t(resize_rows(x,height)),width)))
}

hw_boxes <- function(g,net) {
  scale <- 1600/max(dim(g))
  r <- hw_resize(g,max(1,round(nrow(g)*scale)),max(1,round(ncol(g)*scale)))
  bounds <- stats::quantile(r,c(.005,.8),names=FALSE)
  x <- array(0,c(1,1,32*ceiling(dim(r)/32)))
  x[1,1,seq_len(nrow(r)),seq_len(ncol(r))] <-
    pmax(0,pmin(1,(bounds[2]-r)/max(30,diff(bounds))))
  logits <- onnxr::onnx_run(net,x,simplify=TRUE)[1,1,,]
  boxes <- connected_runs(logits>0,function(left,right,y) {
    w <- max(right)-min(left)+1
    n <- right-left+1
    if (w<6 || sum(n)<12) return(NULL)
    col <- sequence(n,from=left)-min(left)+1
    pitch <- max(2,stats::median(tabulate(col))/.44)
    step <- max(1,floor(pitch/2))
    centres <- tapply(rep(y-1,n),(col-1)%/%step,mean)
    pos <- (as.numeric(names(centres))+.5)*step
    sampled <- if (length(pos)==1) centres else
      stats::approx(pos,as.numeric(centres),seq(-.15*pitch,w+.15*pitch,length.out=24),rule=2)$y
    b <- c(min(left)-1-.15*pitch,min(sampled)-.6*pitch,
           max(right)+.15*pitch,max(sampled)+.55*pitch)*2/scale
    b <- pmax(0,pmin(b,rep(rev(dim(g)),2)))
    if (min(b[3:4]-b[1:2])>=4) b
  })
  Filter(Negate(is.null),boxes)
}

hw_page <- function(img,paths,f,preset) {
  key <- paths[["linenet_v4"]]
  if (is.null(sessions[[key]])) sessions[[key]] <- onnxr::onnx_model(key)
  g <- matrix(round(255*(.299*img[,,1]+.587*img[,,2]+.114*img[,,3])),nrow(img))
  boxes <- hw_boxes(g,sessions[[key]])
  if (!length(boxes)) return(data.frame(text=character(),x0=numeric(),y0=numeric(),
    x1=numeric(),y1=numeric(),confidence=numeric(),review=logical()))
  lines <- do.call(rbind,lapply(boxes,function(b) {
    b <- round(b)
    crop <- g[(b[2]+1):b[4],(b[1]+1):b[3],drop=FALSE]
    pad <- round(.09*nrow(crop))
    edge <- function(n) pmin(n,pmax(1,seq_len(n+2*pad)-pad))
    crop <- crop[edge(nrow(crop)),edge(ncol(crop)),drop=FALSE]
    w <- min(4096,max(8,round(ncol(crop)*64/nrow(crop))))
    z <- hw_line(hw_resize(crop,64,w)/255,f,preset,TRUE,paths)
    data.frame(text=z$text,x0=b[1],y0=b[2],x1=b[3],y1=b[4],
               confidence=z$confidence,review=z$review)
  }))
  lines[order(lines$y0,lines$x0),]
}
