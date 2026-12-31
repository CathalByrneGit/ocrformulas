# Schemas are data. The same representation is used in R and JSON.
#' Define a named record
#'
#' Group named fields into a reusable extraction schema. Objects can nest.
#' Names start with a letter or underscore and contain letters, digits or
#' underscores.
#'
#' @param ... Named field specifications, scalar type names, objects or arrays.
#' @returns A data-only object specification. Extraction produces a named list.
#' @seealso [ocr_field()], [ocr_array()], [ocr_extract()]
#' @export
#' @examples
#' ocr_object(reference = "string", amount = ocr_field("number", min = 0))
ocr_object <- function(...) list(type="object",properties=list(...))

#' Define repeated fields or table rows
#'
#' Collect repeated scalar labels as a vector or map an object of scalar fields
#' to table columns.
#'
#' A matching first-row heading can include a table. Complete rows with
#' different column IDs use horizontal order. Check positional flags with
#' [ocr_evidence()].
#'
#' @param item A scalar field for repeated labels or an object of scalar
#'   columns for matching table rows.
#' @param required If TRUE, request review when absent. Missing values are
#'   never invented.
#' @returns A data-only array specification. Arrays of objects produce data
#'   frames.
#' @seealso [ocr_object()], [ocr_field()], [ocr_extract()]
#' @export
#' @examples
#' ocr_array(ocr_field("integer", label = "Code"))
#' ocr_array(ocr_object(sku = "string", quantity = ocr_field("integer", label = "Qty")))
ocr_array <- function(item,required=TRUE) list(type="array",items=item,required=required)

#' Define a typed scalar field
#'
#' Match literal labels and convert the associated value. Patterns apply before
#' conversion and numeric bounds apply afterwards.
#'
#' Boolean fields accept true/false, yes/no or 1/0. Date parsing requires an
#' exact match. Enum results are factors. Use a trusted schema when supplying a
#' regular expression.
#'
#' @param type One of string, integer, number, boolean, date or enum.
#'   Character, numeric and logical are supported as lowercase aliases.
#' @param label Literal case-insensitive label or vector of alternatives.
#'   Defaults to the field name with underscores replaced by spaces.
#' @param description Optional context for a custom resolver.
#' @param required If TRUE, request review when absent. Missing values are
#'   never invented.
#' @param position Use auto for inline, right, then below, or select just one
#'   of these positions.
#' @param pattern Optional Perl-compatible regular expression tested on the
#'   trimmed raw value.
#' @param format Exact date format. Defaults to ISO dates or day/month/year
#'   with slashes.
#' @param decimal Decimal point or comma. The other separator groups thousands.
#' @param choices Allowed enum strings. Matching ignores case.
#' @param min,max Inclusive numeric bounds.
#' @returns A data-only field specification for [ocr_object()] or
#'   [ocr_array()].
#' @seealso [ocr_object()], [ocr_array()], [ocr_extract()]
#' @export
#' @examples
#' ocr_field("number", label = c("Total", "Total Due"), min = 0)
#' ocr_field("date", label = "Issued", format = "%d/%m/%Y")
ocr_field <- function(type="string",label=NULL,description=NULL,required=TRUE,
                      position="auto",pattern=NULL,format=NULL,decimal=".",
                      choices=NULL,min=NULL,max=NULL) {
  Filter(Negate(is.null),list(type=type,label=label,description=description,
    required=required,position=position,pattern=pattern,format=format,
    decimal=decimal,choices=choices,min=min,max=max))
}

schema_strings <- function(x) {
  if (is.list(x)) {
    stopifnot(is.null(names(x)),all(vapply(x,text1,logical(1))))
    x <- unlist(x,use.names=FALSE)
  }
  stopifnot(is.character(x),length(x)>0,!anyNA(x),all(nzchar(trimws(x))))
  trimws(x)
}

schema_field <- function(s,name,depth=0L) {
  if (depth>12L) stop("Schema nesting exceeds 12 levels")
  if (text1(s)) s <- list(type=s)
  stopifnot(is.list(s),text1(s[["type"]]))
  s$type <- switch(s$type,character="string",numeric="number",logical="boolean",s$type)
  if (s$type=="object") {
    fields(s,c("type","properties"))
    props <- s$properties
    stopifnot(is.list(props),length(props)>0,!is.null(names(props)),
              !anyDuplicated(names(props)),all(grepl("^[[:alpha:]_][[:alnum:]_]*$",names(props))))
    s$properties <- Map(function(x,n) schema_field(x,n,depth+1L),props,names(props))
    return(s)
  }
  if (is.null(s$required)) s$required <- TRUE
  stopifnot(is.logical(s$required),length(s$required)==1,!is.na(s$required))
  if (s$type=="array") {
    fields(s,c("type","items","required"))
    s$items <- schema_field(s$items,name,depth+1L)
    stopifnot(!s$items$type %in% c("array","table"))
    if (s$items$type=="object") {
      for (p in s$items$properties)
        if (p$type %in% c("object","array","table")) stop("Table columns must be scalar")
    }
    return(s)
  }
  if (s$type=="table") {
    fields(s,c("type","required"))
    return(s)
  }
  fields(s,c("type","required"),c("label","description","position","pattern",
                                  "format","decimal","choices","min","max"))
  stopifnot(s$type %in% c("string","integer","number","date","boolean","enum"))
  if (!is.null(s$description)) stopifnot(text1(s$description))
  if (is.null(s$label)) s$label <- gsub("_"," ",name,fixed=TRUE)
  s$label <- schema_strings(s$label)
  if (is.null(s$position)) s$position <- "auto"
  stopifnot(text1(s$position),s$position %in% c("auto","inline","right","below"))
  if (!is.null(s$pattern)) {
    stopifnot(text1(s$pattern))
    grepl(s$pattern,"",perl=TRUE)
  }
  if (s$type=="enum") {
    s$choices <- schema_strings(s$choices)
    stopifnot(!anyDuplicated(tolower(s$choices)))
  } else stopifnot(is.null(s$choices))
  if (is.null(s$decimal)) s$decimal <- "."
  stopifnot(text1(s$decimal),s$decimal %in% c(".",","))
  if (!is.null(s$format)) stopifnot(s$type=="date",text1(s$format))
  for (bound in list(s$min,s$max)) if (!is.null(bound))
    stopifnot(s$type %in% c("integer","number"),is.numeric(bound),length(bound)==1,is.finite(bound))
  if (!is.null(s$min) && !is.null(s$max)) stopifnot(s$min<=s$max)
  s
}

extraction_schema <- function(schema) {
  if (text1(schema)) {
    stopifnot(file.exists(schema))
    schema <- jsonlite::parse_json(paste(readLines(schema,warn=FALSE,encoding="UTF-8"),collapse="\n"))
  }
  if (!is.list(schema)) stop("Supply a named schema or local JSON file")
  if (!identical(schema[["type"]],"object") && !identical(schema[["type"]],"array"))
    schema <- list(type="object",properties=schema)
  s <- schema_field(schema,"result")
  if (s$type=="array" && s$items$type!="object")
    stop("Use a named object for a repeated scalar field")
  s
}

parse_field <- function(raw,s) {
  missing <- switch(s$type,string=NA_character_,integer=NA_integer_,number=NA_real_,
                    date=as.Date(NA_character_),boolean=NA,enum=factor(NA_character_,levels=s$choices))
  if (!text1(raw)) return(missing)
  x <- trimws(raw)
  if (!nzchar(x) || (!is.null(s$pattern) && !grepl(s$pattern,x,perl=TRUE))) return(missing)
  if (s$type=="string") return(x)
  if (s$type=="enum") return(factor(s$choices[match(tolower(x),tolower(s$choices))],levels=s$choices))
  if (s$type=="boolean") return(c(TRUE,FALSE,TRUE,FALSE,TRUE,FALSE)[match(tolower(x),c("true","false","yes","no","1","0"))])
  if (s$type=="date") {
    formats <- if (is.null(s$format)) c("%Y-%m-%d","%d/%m/%Y") else s$format
    for (fmt in formats) {
      date <- as.Date(x,format=fmt)
      if (!is.na(date) && format(date,fmt)==x) return(date)
    }
    return(missing)
  }
  x <- sub("^([-+]?)\\p{Sc}\\s*","\\1",x,perl=TRUE)
  if (s$decimal==",") x <- chartr(",.",".,",x)
  if (!grepl("^[+-]?([0-9]+|[0-9]{1,3}(,[0-9]{3})+)([.][0-9]+)?$",x)) return(missing)
  n <- as.numeric(gsub(",","",x,fixed=TRUE))
  if (!is.finite(n) || (!is.null(s$min) && n<s$min) || (!is.null(s$max) && n>s$max))
    return(missing)
  if (s$type=="integer") {
    if (n!=trunc(n) || abs(n)>.Machine$integer.max) return(missing)
    return(as.integer(n))
  }
  n
}
