# Single-pass DetFast box decoder, adapted from Pleias-OCR det.py.
pleias_boxes <- function(seg, top, bottom, scale, size, threshold) {
  boxes <- connected_runs(stats::plogis(seg) > threshold, function(left,right,y) {
    counts <- right-left+1L
    if (sum(counts)<3L) return(NULL)
    col <- sequence(counts,from=left)
    row <- rep(y,counts)
    xy <- cbind(row,col)
    lo <- mean(row-.5-top[xy])
    hi <- mean(row-.5+bottom[xy])
    pad <- .15*max(1,hi-lo)
    limits <- c(size[2L],size[1L],size[2L],size[1L])
    box <- pmin(limits,pmax(0,c(min(left)-1-pad,lo,max(right)+pad,hi)*2/scale))
    if (all(box[3:4]-box[1:2]>=3)) box
  })
  Filter(Negate(is.null),boxes)
}

pleias_upright_page <- function(img, page, f, preset, paths) {
  size <- dim(img)[1:2]
  gray <- matrix(round(255*(.299*img[,,1]+.587*img[,,2]+.114*img[,,3])),size[1L])
  cfg <- jsonlite::read_json(paths[["manifest"]],simplifyVector=TRUE)$defaults
  canvas <- cfg$det_canvas
  if (isTRUE(cfg$det_landscape) && size[2L]>1.15*size[1L] && canvas[1L]>canvas[2L])
    canvas <- rev(canvas)
  scale <- min(canvas/size)
  dims <- pmax(1,floor(size*scale))
  x <- array(0,c(1L,1L,canvas))
  x[1L,1L,seq_len(dims[1L]),seq_len(dims[2L])] <- 1-hw_resize(gray,dims[1L],dims[2L])/255
  key <- paths[["detector"]]
  if (is.null(sessions[[key]])) sessions[[key]] <- onnxr::onnx_model(key)
  z <- onnxr::onnx_run(sessions[[key]],x)
  boxes <- pleias_boxes(z$seg[1,1,,],z$dist[1,1,,],z$dist[1,2,,],
                        scale,size,cfg$det_thr)
  line_formula <- f
  line_formula$pipeline <- "pleias-ctc-line-v1"
  reads <- lapply(boxes,function(b) {
    h <- b[4L]-b[2L]
    pad <- .09*h
    w <- round((b[3L]-b[1L]+2*pad)*64/(h+2*pad))
    if (w<8 || w>4096) return(NULL)
    lo <- floor(pmax(0,b[1:2]-pad))+1L
    hi <- ceiling(pmin(rev(size),b[3:4]+pad))
    crop <- gray[seq.int(lo[2L],hi[2L]),seq.int(lo[1L],hi[1L]),drop=FALSE]
    read <- hw_line(hw_resize(crop,64L,w)/255,line_formula,preset,TRUE,
                    paths[c("network","vocabs")])
    if (!nzchar(read$text)) return(NULL)
    data.frame(text=read$text,x0=b[1L],y0=b[2L],x1=b[3L],y1=b[4L],
               confidence=read$confidence,review=read$review)
  })
  lines <- do.call(rbind,reads)
  tables <- list()
  if (is.null(lines)) {
    lines <- data.frame(text=character(),x0=numeric(),y0=numeric(),
                        x1=numeric(),y1=numeric(),confidence=numeric(),review=logical())
  } else {
    lines <- lines[order(round((lines$y0+lines$y1)/16),lines$x0),]
    m <- load_rel2(c(network=paths[["layout"]],glyphs=paths[["glyphs"]]))
    a <- features(lines,size[2L],size[1L],m$glyph)
    out <- infer(m$net,a$f,a$ge)
    tables <- lapply(decode(lines,out,.5),resolve_headers)
  }
  list(page=page,width=size[2L],height=size[1L],lines=lines,tables=tables)
}
