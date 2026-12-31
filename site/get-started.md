---
title: Get started
---

Read an invoice, inspect its line items and check a total against the original
image. This walkthrough uses the [sample invoice](https://github.com/CathalByrneGit/ocr-formulas/blob/main/fixtures/invoices/invoice.png).

## Install the reader

```r
install.packages(c("remotes", "png", "pdftools", "onnxr"))
remotes::install_github("CathalByrneGit/ocrformulas")
onnxr::onnx_install()
library(ocrformulas)
```

## Download the example and models

```r
base <- "https://raw.githubusercontent.com/CathalByrneGit/ocr-formulas/main/"
download.file(paste0(base, "fixtures/invoices/invoice.png"), "invoice.png", mode = "wb")
ocr_install("ppocr-v5-english")
ocr_install("pleias-tables")
```

The two models handle English recognition and table layout. Downloads are
verified against the selected formula. Your document stays on your computer.

## Read once

```r
doc <- ocr_read("invoice.png", model = "auto", offline = TRUE)
plot(doc)
ocr_tables(doc, format = "wide")[[1]]
```

| SKU | Description | Qty | Amount |
|---|---|---:|---:|
| A-100 | Steel bracket | 4 | €120.00 |
| B-220 | Hinge set | 2 | €45.50 |

## Ask for a typed value

Use [ocr_extract()](/manual/ocr-extract.html) with the document returned by [ocr_read()](/manual/ocr-read.html).

```r
bill <- ocr_extract(doc, list(total = ocr_field("number", label = "Total Due")))
bill$total
# [1] 203.57
ocr_evidence(bill)
```

The cropped text includes the currency symbol. The numeric value is ready
for arithmetic. Keep the evidence when currency matters.

## Choose a reader

| Source | Reader | What to check |
|---|---|---|
| Digital PDF | pleias-tables | The page has an embedded text layer |
| English scan | ppocr-v5-english | Orientation and resolution |
| Mixed PDF | auto | A footer alone can trigger embedded extraction |
| Positioned text | pleias-tables | Supply page width and height in box units |

Continue to [Extract fields](/extraction.html) to capture the customer,
invoice date and typed line items together.
