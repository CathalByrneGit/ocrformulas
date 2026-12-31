# Positive angles turn clockwise in image coordinates.
turn_image <- function(img,angle) {
  angle <- angle %% 360
  if (angle==0) return(img)
  h <- nrow(img); w <- ncol(img)
  if (angle==90) return(aperm(img[h:1,,,drop=FALSE],c(2,1,3)))
  if (angle==180) return(img[h:1,w:1,,drop=FALSE])
  if (angle==270) return(aperm(img[,w:1,,drop=FALSE],c(2,1,3)))
  a <- angle*pi/180
  c0 <- cos(a); s <- sin(a)
  H <- ceiling(abs(h*c0)+abs(w*s)); W <- ceiling(abs(w*c0)+abs(h*s))
  out <- array(1,c(H,W,3))
  for (start in seq.int(1L,H,by=128L)) {
    rows <- start:min(H,start+127L)
    y <- rep(rows-(H+1)/2,W)
    x <- rep(seq_len(W)-(W+1)/2,each=length(rows))
    i <- round(y*c0-x*s+(h+1)/2)
    j <- round(x*c0+y*s+(w+1)/2)
    ok <- i>=1 & i<=h & j>=1 & j<=w
    k <- i+(j-1)*h
    for (ch in 1:3) out[rows,,ch] <- ifelse(ok,img[ifelse(ok,k+(ch-1)*w*h,1)],1)
  }
  out
}

skew_angle <- function(img) {
  stride <- max(1,ceiling(max(dim(img))/1200))
  gray <- img[seq.int(1,nrow(img),by=stride),seq.int(1,ncol(img),by=stride),2,drop=FALSE]
  ink <- which(gray<.5,arr.ind=TRUE)
  if (nrow(ink)<30) return(0)
  ink <- ink[seq.int(1,nrow(ink),by=max(1,ceiling(nrow(ink)/50000))),,drop=FALSE]
  angles <- c(0,seq(-5,5,by=.25))
  scores <- vapply(angles,function(a) {
    y <- round(ink[,1]+tan(a*pi/180)*ink[,2])
    sum(as.numeric(tabulate(y-min(y)+1))^2)
  },numeric(1))
  if (max(scores)<1.08*scores[1]) 0 else angles[which.max(scores)]
}

page_image <- function(input,i,dpi) {
  if (!is_pdf(input)) return(rgb_input(input))
  a <- pdftools::pdf_render_page(input,page=i,dpi=dpi)
  rgb_input(aperm(array(as.numeric(a)/255,dim(a)),c(3,2,1)))
}

is_pdf <- function(input) text1(input) && grepl("[.]pdf$",input,ignore.case=TRUE)

page_numbers <- function(input,pages) {
  if (!is_pdf(input)) {
    stopifnot(is.null(pages))
    return(1L)
  }
  if (!requireNamespace("pdftools",quietly=TRUE)) stop("Install pdftools for PDFs")
  stopifnot(file.exists(input))
  n <- pdftools::pdf_info(input)$pages
  if (is.null(pages)) return(seq_len(n))
  stopifnot(is.numeric(pages),length(pages)>0,all(pages %in% seq_len(n)))
  as.integer(pages)
}

# Select a single left-to-right gutter only when both columns have support.
column_order <- function(d,width) {
  if (nrow(d)<4) return(seq_len(nrow(d)))
  cuts <- seq(.3,.7,by=.025)*width
  for (cut in cuts[order(abs(cuts-width/2))]) {
    left <- which(d$x1<cut)
    right <- which(d$x0>cut)
    if (length(left)>=2 && length(right)>=2 && length(left)+length(right)==nrow(d))
      return(c(left[order(d$y0[left])],right[order(d$y0[right])]))
  }
  seq_len(nrow(d))
}

auto_document <- function(input,pages,preset,offline,controls,
                          page_model=ocr_info("ppocr-v5-english"),
                          layout=ocr_info("pleias-tables"),reader=NULL,min_chars=1L,
                          threshold=layout$presets[[preset]]$threshold,
                          formula=list(id="auto",recognizer=page_model,layout=layout)) {
  ids <- page_numbers(input,pages)
  use_pdf <- is_pdf(input) && identical(controls$rotation,0) && !controls$deskew
  if (use_pdf) {
    words <- pdftools::pdf_data(input)
    sizes <- pdftools::pdf_pagesize(input)
  }
  stopifnot(preset %in% intersect(names(layout$presets),names(page_model$presets)))
  result <- lapply(ids,function(i) {
    embedded <- use_pdf && sum(nchar(trimws(words[[i]]$text)))>=min_chars
    if (embedded) {
      p <- list(width=sizes$width[i],height=sizes$height[i],lines=pdf_lines(words[[i]]))
    } else if (!is.null(reader)) {
      p <- reader(input,preset,if(is_pdf(input)) i,NULL,NULL,offline,controls)$pages[[1]]
    } else {
      p <- read_pages(input,page_model,preset,if(is_pdf(input)) i,offline,
                      controls=controls)$pages[[1]]
    }
    p$page <- i
    p$source <- if (embedded) "embedded" else "ocr"
    p$tables <- list()
    if (nrow(p$lines)>2048) {
      warning("Skipping layout above 2048 lines on page ",i)
    } else if (nrow(p$lines)) {
      m <- load_rel2(fetch(layout,offline))
      a <- features(p$lines,p$width,p$height,m$glyph)
      out <- infer(m$net,a$f,a$ge)
      p$tables <- lapply(decode(p$lines,out,threshold),resolve_headers)
    }
    p
  })
  structure(list(formula=formula,
                 preset=preset,pages=result),class="ocr_document")
}
