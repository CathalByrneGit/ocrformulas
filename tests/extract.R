library(ocrformulas)
lines <- data.frame(text=c("Invoice No: INV-2","Date: 31/01/2026","Bill to:","Acme",
                           "Total","1.234,56","Paid: Yes","Status: OPEN","Code: 8",
                           "Qty","Item","2","Paper"),
                    x0=c(0,0,0,0,0,70,0,0,0,0,100,0,100),
                    y0=c(0,20,40,58,80,81,100,120,140,160,160,180,180))
lines$x1 <- lines$x0+60
lines$y1 <- lines$y0+20
lines$confidence <- .94
lines$review <- FALSE
tab <- transform(lines[10:13,],line=10:13,row=c(1,1,2,2),column=c(1,2,1,2))
p <- list(page=3L,width=300,height=250,lines=lines,tables=list(tab))
doc <- structure(list(pages=list(p)),class="ocr_document")
schema <- ocr_object(
  number=ocr_field(label=c("Invoice No","Invoice Number"),pattern="^INV-"),
  date="date", customer=ocr_field(label="Bill to",position="below"),
  total=ocr_field("number",decimal=",",position="right",min=0),
  paid="boolean", status=ocr_field("enum",choices=c("open","closed")),
  codes=ocr_array(ocr_field("integer",label="Code")),
  absent=ocr_field("integer",required=FALSE), supplier="character",
  items=ocr_array(ocr_object(qty="integer",item="string")))
z <- ocr_extract(doc,schema)
e <- ocr_evidence(z)
stopifnot(z$number=="INV-2",z$date==as.Date("2026-01-31"),z$customer=="Acme",
          identical(z$total,1234.56),isTRUE(z$paid),is.factor(z$status),z$status=="open",
          identical(z$codes,8L),identical(z$absent,NA_integer_),is.na(z$supplier),
          !e$review[e$field=="absent"],e$review[e$field=="supplier"],
          e$line[e$field=="total"]==6,e$confidence[e$field=="total"]==.94,
          identical(z$items$qty,2L),z$items$item=="Paper",
          is.list(jsonlite::parse_json(ocr_json(z))$codes))
z <- ocr_extract(doc,schema$properties$items)
stopifnot(is.data.frame(z),z$item=="Paper",startsWith(ocr_json(z),"["))
doc$pages[[2]] <- p
doc$pages[[2]]$page <- 4L
z <- ocr_extract(doc,list(code="integer",all=ocr_array(ocr_field("integer",label="Code"))))
stopifnot(is.na(z$code),identical(z$all,c(8L,8L)),all(ocr_evidence(z)$status[1:2]=="ambiguous"))
z <- ocr_extract(doc,list(code="integer"),resolve=function(field,candidates,doc) 2L)
stopifnot(z$code==8L,ocr_evidence(z)$page==4L,ocr_evidence(z)$review)
doc$pages <- list(p)
doc$pages[[1]]$tables <- list()
doc$pages[[1]]$lines$text[2] <- "Date: 31/02/2026"
z <- ocr_extract(doc,schema)
stopifnot(is.na(z$date),nrow(z$items)==0,is.integer(z$items$qty))
z <- ocr_extract(doc,list(code=ocr_field("integer",max=7L)))
stopifnot(is.na(z$code),ocr_evidence(z)$status=="invalid")
fails <- function(x) inherits(try(ocr_extract(doc,x),silent=TRUE),"try-error")
stopifnot(fails(list(v="unknown")),fails(list(v=list(type="number",script="bad"))),
          fails(ocr_object(a="date",a="boolean")),fails(ocr_object(v=ocr_array(ocr_array("date")))))
