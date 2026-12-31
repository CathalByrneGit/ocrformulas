pdf_lines <- function(w) {
  if (!nrow(w)) return(data.frame(text=character(),x0=numeric(),y0=numeric(),x1=numeric(),y1=numeric()))
  # Anchor each row to its first word so small offsets cannot accumulate.
  mid <- w$y+w$height/2
  ord <- order(mid,w$x)
  row <- integer(nrow(w))
  anchor <- ord[1L]
  for (i in ord) {
    if (mid[i]-mid[anchor] > 0.3*min(w$height[i],w$height[anchor]))
      anchor <- i
    row[i] <- anchor
  }
  ord <- order(mid[row],w$x)
  row <- row[ord]
  w <- w[ord,]
  gap <- w$x[-1]-(w$x+w$width)[-nrow(w)]
  id <- cumsum(c(TRUE,diff(row)!=0 | gap>0.65*w$height[-1] | gap< -1))
  do.call(rbind,lapply(split(w,id),function(z)
    data.frame(text=paste(z$text,collapse=" "),x0=min(z$x),y0=min(z$y),
               x1=max(z$x+z$width),y1=max(z$y+z$height))))
}

ocr_read <- function(input, model="pleias-tables", preset="default",
                     pages=NULL, width=NULL, height=NULL, offline=FALSE) {
  f <- ocr_info(model)
  stopifnot(matches(preset,"^[a-z][a-z0-9-]*\\z"), preset %in% names(f$presets))
  if (f$pipeline=="recipe-v1") {
    stopifnot(is.null(pages),is.null(width),is.null(height))
    return(compile_recipe(f)(input,preset,offline))
  }
  if (f$pipeline %in% c("paddle-page-v1","pleias-linenet-v1","pleias-upright-page-v1")) {
    stopifnot(is.null(width),is.null(height))
    return(read_pages(input,f,preset,pages,offline))
  }
  if (f$pipeline %in% c("myna-greedy-ink-v1","pleias-ctc-line-v1")) {
    stopifnot(is.null(pages),is.null(width),is.null(height))
    if (f$pipeline=="myna-greedy-ink-v1") return(myna_line(input,f,preset,offline))
    return(hw_line(input,f,preset,offline))
  }
  if (f$pipeline=="pleias-hw-v1") {
    stopifnot(is.null(pages),is.null(width),is.null(height))
    return(hw_line(input,f,preset,offline))
  }
  if (f$pipeline=="pleias-math-v1") {
    stopifnot(is.null(pages),is.null(width),is.null(height))
    return(math_line(input,f,preset,offline))
  }
  if (f$pipeline=="paddle-ctc-v1") {
    stopifnot(is.null(pages),is.null(width),is.null(height))
    return(read_line(input,f,preset,offline))
  }
  if (is.data.frame(input)) {
    stopifnot(is.null(pages),is.numeric(width),is.numeric(height),
              length(width)==1,length(height)==1)
    pages <- 1L
    lines <- list(input)
  } else {
    if (!requireNamespace("pdftools",quietly=TRUE)) stop("Install pdftools for PDFs")
    stopifnot(is.character(input),length(input)==1,file.exists(input))
    size <- pdftools::pdf_pagesize(input)
    if (is.null(pages)) pages <- seq_len(nrow(size))
    stopifnot(is.numeric(pages),length(pages)>0,all(pages %in% seq_len(nrow(size))))
    width <- size$width[pages]
    height <- size$height[pages]
    lines <- lapply(pdftools::pdf_data(input)[pages],pdf_lines)
  }
  stopifnot(all(is.finite(c(width,height))),all(c(width,height)>0))
  m <- load_rel2(fetch(f,offline))
  results <- lapply(seq_along(lines),function(j) {
    x <- lines[[j]][,c("text","x0","y0","x1","y1")]
    if (!nrow(x)) {
      warning("No embedded text on page ",pages[j])
      return(list(page=pages[j],width=width[j],height=height[j],lines=x,tables=list()))
    }
    stopifnot(is.character(x$text),!anyNA(x),nrow(x)>0,nrow(x)<=2048,
              all(vapply(x[-1],is.numeric,logical(1))),all(is.finite(as.matrix(x[-1]))),
              all(x$x1>x$x0),all(x$y1>x$y0))
    x <- x[order(round((x$y0+x$y1)/16),x$x0),]
    a <- features(x,width[j],height[j],m$glyph)
    out <- infer(m$net,a$f,a$ge)
    list(page=pages[j],width=width[j],height=height[j],lines=x,
         tables=lapply(decode(x,out,f$presets[[preset]]$threshold),resolve_headers))
  })
  structure(list(formula=f,preset=preset,pages=results),class="ocr_document")
}

ocr_tables <- function(result) {
  stopifnot(inherits(result,"ocr_document"))
  unname(do.call(c,lapply(result$pages,function(p)
    lapply(p$tables,function(x) transform(x,page=p$page)))))
}
