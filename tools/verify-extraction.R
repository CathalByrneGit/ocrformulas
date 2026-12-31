library(ocrformulas)
root <- "../ocr-formulas"
schema <- file.path(root,"extraction/invoice.json")
check <- function(file,id,date,customer,total,qty,amount) {
  input <- file.path(root,"fixtures/invoices",paste0(file,".png"))
  z <- ocr_extract(input,schema,offline=TRUE)
  e <- ocr_evidence(z)
  stopifnot(identical(z$invoice_number,id),identical(z$invoice_date,as.Date(date)),
            identical(z$customer,customer),identical(z$total,total),
            identical(z$items$quantity,qty),identical(z$items$amount,amount),
            e$confidence[e$field=="total"]>0,
            jsonlite::validate(ocr_json(z)))
  if (file=="nested") {
    stopifnot(any(e$status=="positional"),all(e$review[e$status=="positional"]),
              is.na(z$vat),!e$review[e$field=="vat"])
  } else stopifnot(z$subtotal==165.5,z$vat==38.07)
  message(id," matched ",nrow(z$items)," items and total ",z$total)
}
check("invoice","INV-2026-0042","2026-03-12","Acme Widgets Ltd",203.57,c(4L,2L),c(120,45.5))
check("nested","INV-2026-118","2026-11-04","Acme Ltd",183.4,c(4L,10L,2L),c(48,125.5,9.9))
