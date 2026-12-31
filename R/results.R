ocr_tables <- function(result,format=c("long","wide")) {
  stopifnot(inherits(result,"ocr_document"))
  format <- match.arg(format)
  tables <- list()
  for (p in result$pages) for (tab in p$tables) {
    tab$page <- p$page
    tables[[length(tables)+1L]] <- if (format=="long") tab else wide_table(tab)
  }
  tables
}

wide_table <- function(tab) {
  grid <- matrix(NA_character_,max(tab$row),max(tab$column))
  for (i in seq_len(nrow(tab))) {
    r <- tab$row[i]; j <- tab$column[i]
    value <- grid[r,j]
    grid[r,j] <- if (is.na(value)) tab$text[i] else paste(value,tab$text[i],sep="\n")
  }
  data <- as.data.frame(grid,stringsAsFactors=FALSE)
  attr(data,"page") <- tab$page[1]
  data
}

ocr_text <- function(result,order=c("rows","columns")) {
  order <- match.arg(order)
  if (!inherits(result,"ocr_document")) {
    stopifnot(is.list(result),is.character(result$text))
    return(result$text)
  }
  vapply(result$pages,function(p) {
    d <- p$lines
    if (order=="columns") d <- d[column_order(d,p$width),,drop=FALSE]
    paste(d$text,collapse="\n")
  },character(1),USE.NAMES=FALSE)
}

as.data.frame.ocr_document <- function(x,row.names=NULL,optional=FALSE,...) {
  blocks <- lapply(x$pages,function(p) {
    d <- p$lines
    if (is.null(d$confidence)) d$confidence <- rep(NA_real_,nrow(d))
    if (is.null(d$review)) d$review <- rep(NA,nrow(d))
    data.frame(page=rep(p$page,nrow(d)),d,row.names=NULL)
  })
  do.call(rbind,blocks)
}

print.ocr_document <- function(x,...) {
  d <- as.data.frame(x)
  cat(x$formula$id,"|",length(x$pages),"pages |",nrow(d),"lines |",
      length(ocr_tables(x)),"tables |",sum(d$review,na.rm=TRUE),"lines for review\n")
  invisible(x)
}

plot.ocr_document <- function(x,page=1L,...) {
  p <- x$pages[[page]]
  graphics::plot(NA,xlim=c(0,p$width),ylim=c(p$height,0),asp=1,xlab="x",ylab="y",...)
  d <- p$lines
  color <- rep("#206C58",nrow(d))
  color[which(d$review %in% TRUE)] <- "#CC6600"
  graphics::rect(d$x0,d$y0,d$x1,d$y1,border=color)
  for (t in p$tables)
    graphics::rect(min(t$x0),min(t$y0),max(t$x1),max(t$y1),border="#2766CA",lwd=2)
  r <- p$rejected
  if (!is.null(r) && nrow(r)) graphics::rect(r$x0,r$y0,r$x1,r$y1,border="#B52030")
  invisible(x)
}

ocr_json <- function(result) {
  schema <- attr(result,"ocr_schema",exact=TRUE)
  if (is.null(schema)) {
    result <- unclass(result)
  } else {
    # Preserve the shape of one-element arrays when auto_unbox is enabled.
    encode <- function(x,s) {
      if (s$type=="object") return(Map(encode,x,s$properties))
      if (s$type=="array" && s$items$type!="object") return(I(x))
      x
    }
    attr(result,"ocr_schema") <- attr(result,"evidence") <- NULL
    result <- encode(result,schema)
  }
  jsonlite::toJSON(result,auto_unbox=TRUE,na="null",digits=NA,dataframe="rows")
}

ocr_csv <- function(result,file) {
  stopifnot(inherits(result,"ocr_document"))
  utils::write.csv(as.data.frame(result),file,row.names=FALSE,fileEncoding="UTF-8")
  invisible(file)
}

ocr_markdown <- function(result) {
  if (!inherits(result,"ocr_document")) return(ocr_text(result))
  page_text <- function(p) {
    lines <- p$lines$text
    for (tab in p$tables) {
      cells <- as.matrix(wide_table(tab))
      cells[is.na(cells)] <- ""
      cells[] <- gsub("\n","<br>",gsub("|","&#124;",cells,fixed=TRUE),fixed=TRUE)
      rows <- apply(cells,1,function(x) paste0("| ",paste(x,collapse=" | ")," |"))
      divider <- paste0("|",strrep(" --- |",ncol(cells)))
      if (!any(tab$header[tab$row==1]))
        rows <- c(paste0("|",strrep("   |",ncol(cells))),rows)
      lines[tab$line] <- NA_character_
      lines[min(tab$line)] <- paste(c("",rows[1],divider,rows[-1],""),collapse="\n")
    }
    paste(c(paste("## Page",p$page),"",lines[!is.na(lines)]),collapse="\n")
  }
  paste(vapply(result$pages,page_text,character(1)),collapse="\n\n")
}
