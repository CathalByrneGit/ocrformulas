# A hit always points into the original page. Never pair across pages.
field_hits <- function(doc,s) {
  hits <- list()
  labels <- s$label[order(nchar(s$label),decreasing=TRUE)]
  for (p in doc$pages) {
    d <- p$lines
    text <- trimws(d$text)
    mid <- (d$y0+d$y1)/2
    for (i in seq_along(text)) {
      match <- labels[startsWith(tolower(text[i]),tolower(labels))]
      if (!length(match)) next
      tail <- substring(text[i],nchar(match[1])+1L)
      if (nzchar(tail) && !grepl("^[[:space:]:=]",tail)) next
      raw <- trimws(sub("^[[:space:]:=]+","",tail))
      j <- i
      if (nzchar(raw)) {
        if (!s$position %in% c("inline","auto")) next
      } else {
        if (s$position=="inline") next
        h <- max(1,d$y1[i]-d$y0[i])
        right <- which(d$x0>=d$x1[i]-.2*h & seq_along(mid)!=i & abs(mid-mid[i])<.55*h & d$x0-d$x1[i]<=12*h)
        below <- which(mid>mid[i]+.5*h & d$y0-d$y1[i]<=2*h & abs(d$x0-d$x0[i])<=2*h)
        if (length(right) && s$position!="below") {
          j <- right[which.min(d$x0[right])]
        } else if (length(below) && s$position!="right") {
          j <- below[which.min(d$y0[below]+abs(d$x0[below]-d$x0[i]))]
        } else next
        raw <- text[j]
        if (grepl(":$",raw)) next
      }
      hits[[length(hits)+1L]] <- list(page=p,index=j,raw=raw,label=i)
    }
  }
  hits
}

field_record <- function(path,hit,status,required=TRUE) {
  p <- hit$page
  idx <- hit$index
  lines <- p$lines
  confidence <- if (length(idx) && !is.null(lines$confidence)) lines$confidence[idx] else NA_real_
  review <- (status!="ok" && (required || status!="missing")) ||
    any(lines$review[c(idx,hit$label)] %in% TRUE)
  data.frame(field=path,status=status,review=review,
             page=if(length(idx)) p$page else NA_integer_,
             line=if(length(idx)) idx else NA_integer_,
             raw=if(length(idx)) hit$raw else NA_character_,confidence=confidence,
             x0=if(length(idx)) lines$x0[idx] else NA_real_,
             y0=if(length(idx)) lines$y0[idx] else NA_real_,
             x1=if(length(idx)) lines$x1[idx] else NA_real_,
             y1=if(length(idx)) lines$y1[idx] else NA_real_)
}

typed_values <- function(values,s) {
  if (!length(values)) return(parse_field(NULL,s)[FALSE])
  do.call(c,unname(values))
}

# Map complete rows by horizontal order if header and body column IDs differ.
# Sparse rows only use model column IDs. Never shift values over blank cells.
extract_rows <- function(doc,s,path,record) {
  cols <- s$items$properties
  values <- lapply(cols,function(x) list())
  n <- 0L
  for (p in doc$pages) for (tab in p$tables) {
    heads <- tab[tab$row==min(tab$row),,drop=FALSE]
    heads <- heads[order(heads$x0),,drop=FALSE]
    names_lower <- tolower(trimws(heads$text))
    mapping <- lapply(cols,function(col) which(names_lower %in% tolower(col$label)))
    if (!any(lengths(mapping)>0)) next
    for (r in sort(setdiff(tab$row,heads$row))) {
      row <- tab[tab$row==r,,drop=FALSE]
      row <- row[order(row$x0),,drop=FALSE]
      n <- n+1L
      for (key in names(cols)) {
        col <- cols[[key]]
        header <- mapping[[key]]
        mapped <- which(row$column %in% heads$column[header])
        fallback <- length(header)==1L && nrow(row)==nrow(heads) &&
          !anyDuplicated(row$column) && !anyDuplicated(heads$column) &&
          !identical(as.integer(row$column),as.integer(heads$column))
        if (fallback) mapped <- header
        hit <- NULL
        if (length(header)==1L && length(mapped)==1L)
          hit <- list(page=p,index=row$line[mapped],raw=row$text[mapped])
        v <- parse_field(hit$raw,col)
        status <- if (length(header)>1 || length(mapped)>1) "ambiguous" else
          if (is.null(hit)) "missing" else if(is.na(v)) "invalid" else
          if (fallback) "positional" else "ok"
        record(field_record(sprintf("%s[%d].%s",path,n,key),hit,status,col$required))
        values[[key]][[n]] <- v
      }
    }
  }
  if (!n) record(field_record(path,NULL,"missing",s$required))
  as.data.frame(Map(typed_values,values,cols),check.names=FALSE,stringsAsFactors=FALSE)
}

#' Extract typed fields and repeated rows
#'
#' Apply a named schema to recognized lines and tables. Pass an existing
#' document to try another schema without repeating inference.
#'
#' Multiple scalar matches stay missing unless a resolver selects a candidate.
#' Arrays collect matches across pages. Use only trusted schemas and resolver
#' functions.
#'
#' @param input An existing OCR document or an input accepted by the selected
#'   page reader.
#' @param schema A named list of field specifications, an object or array of
#'   objects, or a path to a local JSON file containing one of these.
#' @param model Model passed to [ocr_read()] for new inputs.
#' @param ... Additional arguments to [ocr_read()] for new inputs.
#' @param resolve Optional trusted R function taking a field specification,
#'   candidate evidence data frame and document. Return a single candidate row
#'   index or NULL to abstain. Called only for ambiguous scalar labels.
#' @returns A named list for an object or a data frame for an array of objects.
#'   Missing or invalid scalars become typed NA values. Missing arrays have
#'   length or row count zero. Use [ocr_evidence()] to inspect status and
#'   location.
#' @seealso [ocr_object()], [ocr_field()], [ocr_array()], [ocr_evidence()]
#' @export
#' @examples
#' invoice <- ocr_object(
#'   number = ocr_field(label = "Invoice No"),
#'   total = ocr_field("number", label = "Total Due", min = 0)
#' )
#' \dontrun{
#' bill <- ocr_extract("invoice.png", invoice, offline = TRUE)
#' bill$total
#' }
ocr_extract <- function(input,schema,model="auto",...,resolve=NULL) {
  stopifnot(is.null(resolve) || is.function(resolve))
  schema <- extraction_schema(schema)
  doc <- if (inherits(input,"ocr_document")) input else ocr_read(input,model=model,...)
  if (!inherits(doc,"ocr_document")) stop("Extraction requires document pages")
  evidence <- list()
  record <- function(row) evidence[[length(evidence)+1L]] <<- row
  extract <- function(s,path) {
    if (s$type=="object") {
      return(Map(function(child,key) extract(child,if(nzchar(path)) paste(path,key,sep=".") else key),
                 s$properties,names(s$properties)))
    }
    if (!nzchar(path)) path <- "result"
    if (s$type=="table") {
      tables <- ocr_tables(doc,"wide")
      record(field_record(path,NULL,if(length(tables)) "ok" else "missing",s$required))
      return(tables)
    }
    many <- s$type=="array"
    if (many && s$items$type=="object") return(extract_rows(doc,s,path,record))
    field <- if (many) s$items else s
    hits <- field_hits(doc,field)
    missing <- parse_field(NULL,field)
    if (!length(hits)) {
      record(field_record(path,NULL,"missing",s$required))
      return(if(many) missing[FALSE] else missing)
    }
    resolved <- FALSE
    if (!many && length(hits)>1 && !is.null(resolve)) {
      candidates <- do.call(rbind,lapply(hits,function(h) field_record(path,h,"ambiguous")))
      pick <- resolve(field,candidates,doc)
      if (!is.null(pick)) {
        stopifnot(is.numeric(pick),length(pick)==1,pick %in% seq_along(hits))
        hits <- hits[pick]
        resolved <- TRUE
      }
    }
    values <- lapply(seq_along(hits),function(i) {
      hit <- hits[[i]]
      v <- parse_field(hit$raw,field)
      status <- if (!many && length(hits)>1) "ambiguous" else if(is.na(v)) "invalid" else if(resolved) "selected" else "ok"
      key <- if (many) sprintf("%s[%d]",path,i) else path
      record(field_record(key,hit,status,field$required))
      v
    })
    if (many) typed_values(values,field) else if(length(hits)>1) missing else values[[1]]
  }
  result <- extract(schema,"")
  attr(result,"ocr_schema") <- schema
  attr(result,"evidence") <- do.call(rbind,evidence)
  result
}

#' Trace extracted fields to source lines
#'
#' Inspect the evidence attached to an extraction. Confidence measures
#' recognition of the source line. Review the field assignment separately.
#'
#' Missing, ambiguous, invalid, positional and resolver-selected values are
#' identified separately. Missing optional fields do not require review.
#'
#' @param result An unmodified result from [ocr_extract()].
#' @returns A data frame with field path, status, review flag, page, line, raw
#'   value, confidence and bounding box. Embedded text can lack confidence.
#' @seealso [ocr_extract()], [ocr_field()]
#' @export
#' @examples
#' \dontrun{
#' doc <- ocr_read("invoice.png", "auto", offline = TRUE)
#' bill <- ocr_extract(doc, list(total = "number"))
#' subset(ocr_evidence(bill), review)
#' }
ocr_evidence <- function(result) {
  evidence <- attr(result,"evidence",exact=TRUE)
  if (is.null(evidence)) stop("Expected an ocr_extract result")
  evidence
}
