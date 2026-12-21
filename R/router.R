# Route visible lines after the native layout pass. Coordinates are in the
# input image. Upright horizontal pages only for this second pass.
route_crop <- function(g,b,pad) {
  lo <- floor(b[1:2]-pad)
  hi <- ceiling(b[3:4]+pad)
  ix <- function(i,n) pmax(1,pmin(n,seq.int(lo[i]+1,hi[i])))
  g[ix(2,nrow(g)),ix(1,ncol(g)),drop=FALSE]
}

route_lines <- function(g,boxes,paths) {
  n <- nrow(boxes)
  height <- pmax(1,boxes[,4]-boxes[,2])
  mh <- sort(height)[floor(n/2)+1L]
  geo <- matrix(0,n,8)
  crops <- vector("list",n)
  for (i in seq_len(n)) {
    b <- boxes[i,]
    raw <- route_crop(g,b,c(.3,.2)*height[i])
    w <- max(8,min(512,round(32*ncol(raw)/nrow(raw))))
    ink <- 1-hw_resize(raw,32,w)/255
    crops[[i]] <- ink
    geo[i,] <- c(b/rep(rev(dim(g)),2),min(4,height[i]/mh),
                 (b[3]-b[1])/ncol(g),mean(ink),diff(stats::quantile(ink,c(.05,.95))))
  }
  net <- function(id) {
    key <- paths[[id]]
    if (is.null(sessions[[key]])) sessions[[key]] <- onnxr::onnx_model(key)
    sessions[[key]]
  }
  widths <- vapply(crops,ncol,integer(1))
  emb <- matrix(0,n,128)
  for (idx in split(order(widths),ceiling(seq_len(n)/384))) {
    w <- widths[idx]
    x <- array(0,c(length(idx),1,32,max(32,8*ceiling(max(w)/8))))
    for (j in seq_along(idx)) x[j,1,,seq_len(w[j])] <- crops[[idx[j]]]
    emb[idx,] <- onnxr::onnx_run(net("route_v2_enc"),x,array(w,length(w)))$emb
  }
  z <- onnxr::onnx_run(net("route_v2_page"),emb,geo)
  list(hw=as.numeric(stats::plogis(z$ink)),math=as.numeric(stats::plogis(z$math)),
       script=max.col(z$script,"first"),page=as.numeric(stats::plogis(z$hw_page)))
}

math_features <- function(d,r,score,confidence,pm,stats,h) {
  plain <- function(x) gsub("\\\\[a-zA-Z]+|[{}$^_[:space:]\\\\]","",x)
  a <- plain(d)
  b <- plain(r)
  a1 <- substr(a,1,300)
  b1 <- substr(b,1,300)
  share <- function(pattern) nchar(gsub(pattern,"",d,perl=TRUE))/max(1,nchar(d))
  c(score,confidence,pm,0,log1p(nchar(d)),log1p(nchar(b)),
    (nchar(b)+1)/(nchar(a)+1),utils::adist(a1,b1)[1]/max(1,nchar(a1),nchar(b1)),
    share("[^[:digit:]]"),share("[^[:alpha:]]"),share("[^[:upper:]]"),
    share("[^][=+*/<>^_(){}|-]"),share("[^ ]"),grepl("=",d,fixed=TRUE),
    sum(utf8ToInt(d)>127)/max(1,nchar(d)),sum(utf8ToInt(r)==92)/max(1,nchar(r)),
    sum(utf8ToInt(r)==36)/max(1,nchar(r)),stats,h)
}

gate <- function(g,x) {
  if (!is.null(g$idx)) x <- x[g$idx+1]
  stats::plogis(sum(g$w*(x-g$mu)/g$sd)+g$b)
}

specialists <- function(page,img,paths,f,preset) {
  lines <- page$lines
  if (page$rotation!=0 || !nrow(lines)) {
    page$routing <- "skipped"
    return(page)
  }
  g <- matrix(round(255*(.299*img[,,1]+.587*img[,,2]+.114*img[,,3])),nrow(img))
  boxes <- as.matrix(lines[c("x0","y0","x1","y1")])
  z <- route_lines(g,boxes,paths)
  page$routing <- z
  if (z$page>=.5 && sum(z$math[z$script!=5]>=.5)<2)
    page$handwriting <- hw_page(img,paths,f,preset)
  lines$alternative <- NA_character_
  lines$specialist <- NA_character_
  lines$alternative_confidence <- NA_real_
  pg <- jsonlite::read_json(paths[["pregate_v0"]],simplifyVector=TRUE)
  accept <- jsonlite::read_json(paths[["accept_v2"]],simplifyVector=TRUE)
  stats <- c(log1p(sum(z$math>=.5)),max(z$math),mean(z$math>=.5))
  h <- boxes[,4]-boxes[,2]
  mh <- max(1,sort(h)[floor(length(h)/2)+1L])
  for (i in which((z$hw>=.5 & z$script==1) | (z$math>=.5 & z$script!=5))) {
    if (z$hw[i]>=.5 && z$script[i]==1) {
      crop <- route_crop(g,boxes[i,],round(.09*h[i]))
      w <- min(4096,max(8,round(ncol(crop)*64/nrow(crop))))
      alt <- hw_line(hw_resize(crop,64,w)/255,f,preset,TRUE,paths)
      kind <- "handwriting"
    } else {
      feat <- function(r,score) math_features(lines$text[i],r,score,
        lines$confidence[i],z$math[i],stats,h[i]/mh)
      if (gate(pg,feat("",0))<.15) next
      crop <- route_crop(g,boxes[i,],4)
      w <- min(2048,max(16,round(ncol(crop)*96/nrow(crop))))
      alt <- math_line(hw_resize(crop,96,w)/255,f,preset,TRUE,paths)
      if (gate(accept,feat(alt$text,alt$confidence))<.5) next
      kind <- "math"
    }
    if (!nzchar(trimws(alt$text))) next
    lines$alternative[i] <- alt$text
    lines$specialist[i] <- kind
    lines$alternative_confidence[i] <- alt$confidence
    if (alt$text!=lines$text[i]) lines$review[i] <- TRUE
  }
  page$lines <- lines
  page
}
