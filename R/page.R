# Merge touching horizontal runs on consecutive rows of the DB probability map.
connected_runs <- function(mask,decode) {
  starts <- which(mask & !cbind(FALSE,mask[,-ncol(mask),drop=FALSE]),arr.ind=TRUE)
  ends <- which(mask & !cbind(mask[,-1,drop=FALSE],FALSE),arr.ind=TRUE)
  if (!nrow(starts)) return(list())
  starts <- starts[order(starts[,1],starts[,2]),,drop=FALSE]
  y <- starts[,1]
  left <- starts[,2]
  right <- ends[order(ends[,1],ends[,2]),2]
  ids <- seq_along(y)
  prev <- integer()
  for (row in split(ids,y)) {
    if (length(prev) && y[row[1]]==y[prev[1]]+1) {
      for (i in row) {
        hits <- prev[left[prev]<=right[i]+1 & right[prev]>=left[i]-1]
        if (!length(hits)) next
        labels <- unique(ids[hits])
        ids[i] <- labels[1]
        if (length(labels)>1) ids[ids %in% labels] <- labels[1]
      }
    }
    prev <- row
  }
  lapply(split(seq_along(y),ids),function(i) decode(left[i],right[i],y[i]))
}

db_boxes <- function(prob) {
  boxes <- connected_runs(prob>0.3,function(left,right,y) {
    x0 <- min(left); x1 <- max(right)
    y0 <- min(y); y1 <- max(y)
    w <- x1-x0+1; h <- y1-y0+1
    if (min(w,h)<3 || mean(prob[y0:y1,x0:x1])<0.5) return(NULL)
    pad <- 1.5*w*h/(2*(w+h))
    c(x0-1-pad,y0-1-pad,x1+pad,y1+pad)
  })
  Filter(Negate(is.null),boxes)
}

detect_lines <- function(img,paths,f,preset,recognize=NULL,max_side=1280,batch_size=1L) {
  size <- dim(img)[1:2]
  dims <- pmax(32,32*round(size*min(1,max_side/max(size))/32))
  idx <- function(k) floor((seq_len(dims[k])-0.5)*size[k]/dims[k])+1
  bgr <- img[idx(1),idx(2),3:1,drop=FALSE]
  norm <- sweep(sweep(bgr,3,c(.485,.456,.406)),3,c(.229,.224,.225),"/")
  key <- paths[["detector"]]
  if (is.null(sessions[[key]])) sessions[[key]] <- onnxr::onnx_model(key)
  x <- array(aperm(norm,c(3,1,2)),c(1,3,dims))
  prob <- onnxr::onnx_run(sessions[[key]],x,simplify=TRUE)[1,1,,]
  boxes <- db_boxes(prob)
  empty <- data.frame(text=character(),x0=integer(),y0=integer(),x1=integer(),
                      y1=integer(),confidence=numeric(),review=logical())
  if (!length(boxes)) return(empty)
  lines <- vector("list",length(boxes))
  for (start in seq.int(1L,length(boxes),by=batch_size)) {
    idx <- seq.int(start,min(length(boxes),start+batch_size-1L))
    coords <- lapply(boxes[idx],function(box) {
      b <- round(box*rep(rev(size/dim(prob)),2))
      lo <- pmin(rev(size)-1,pmax(0,b[1:2]))
      c(lo,pmax(lo+1,pmin(rev(size),b[3:4])))
    })
    crops <- lapply(coords,function(b) img[(b[2]+1):b[4],(b[1]+1):b[3],,drop=FALSE])
    reads <- if (is.null(recognize)) paddle_batch(crops,f,preset,paths) else
      lapply(crops,recognize,preset=preset,paths=paths)
    lines[idx] <- Map(function(b,z)
      data.frame(text=z$text,x0=b[1],y0=b[2],x1=b[3],y1=b[4],
                 confidence=z$confidence,review=z$review),coords,reads)
  }
  d <- do.call(rbind,lines)
  mid <- (d$y0+d$y1)/2
  rows <- integer(nrow(d))
  baseline <- -Inf
  group <- 0L
  for (i in order(mid)) {
    if (mid[i]-baseline > (d$y1[i]-d$y0[i])*0.45) {
      baseline <- mid[i]
      group <- group+1L
    }
    rows[i] <- group
  }
  d[order(rows,d$x0,d$y0,d$x1,d$y1),]
}

read_pages <- function(input,f,preset,pages,offline,recognize=NULL,max_side=1280,controls) {
  pages <- page_numbers(input,pages)
  paths <- fetch(f,offline)
  result <- lapply(pages,function(i) {
    original <- page_image(input,i,controls$dpi)
    read_angle <- function(angle) {
      img <- turn_image(original,angle)
      skew <- if (controls$deskew) skew_angle(img) else 0
      img <- turn_image(img,skew)
      if (f$pipeline=="pleias-upright-page-v1") {
        p <- pleias_upright_page(img,i,f,preset,paths)
      } else {
        lines <- if (f$pipeline=="pleias-linenet-v1") hw_page(img,paths,f,preset) else
          detect_lines(img,paths,f,preset,recognize,max_side,controls$batch_size)
        p <- list(page=i,width=ncol(img),height=nrow(img),lines=lines,tables=list())
      }
      p$dpi <- controls$dpi
      p$rotation <- angle
      p$skew <- skew
      p
    }
    if (!identical(controls$rotation,"auto")) return(read_angle(controls$rotation))
    candidates <- lapply(c(0,90,180,270),read_angle)
    score <- vapply(candidates,function(p)
      sum(nchar(p$lines$text)*pmax(p$lines$confidence-.5,0)),numeric(1))
    candidates[[which.max(score)]]
  })
  structure(list(formula=f,preset=preset,pages=result),class="ocr_document")
}
