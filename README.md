# ocrformulas

Run document recognition locally in R with checksum-verified ONNX models.
The [catalogue](https://github.com/CathalByrneGit/ocr-formulas) supplies
weights, operation settings and verification fixtures. See the
[Function reference](https://cathalbyrnegit.github.io/ocrformulas/manual.html),
[release history](https://cathalbyrnegit.github.io/ocrformulas/news.html) and [verification results](#verification).

## Read a document

```r
install.packages(c("digest", "jsonlite", "onnxr", "pdftools", "png", "remotes"))
onnxr::onnx_install()
remotes::install_github("CathalByrneGit/ocrformulas")

library(ocrformulas)
ocr_install("ppocr-v5-english")
ocr_install("pleias-tables")
doc <- ocr_read("report.pdf", model = "auto", offline = TRUE)
print(doc)
ocr_text(doc)
ocr_tables(doc, format = "wide")
plot(doc, page = 1)
```

The existing default, pleias-tables, accepts embedded PDF text or positioned
lines. Use auto for a mixture of digital pages and English scans. It chooses
embedded text on any page with nonblank words, even if the only word is a
footer. Force ppocr-v5-english on partial or unreliable text layers. Use
`pages` to select PDF pages in a specific order. A page's `source` in auto
mode identifies embedded text (PDF points) or OCR (pixels). Coordinates
start at the top left of each corrected page.

## Extract typed fields

Define one record with named fields. Repeated table rows become a data frame.
Use the [sample invoice](https://github.com/CathalByrneGit/ocr-formulas/blob/main/fixtures/invoices/invoice.png)
with the models installed above.

```r
invoice <- ocr_object(
  number = ocr_field(label = c("Invoice Number", "Invoice No")),
  customer = ocr_field(label = "Bill to", position = "below"),
  total = ocr_field("number", label = c("Total Due", "Total"), min = 0),
  items = ocr_array(ocr_object(sku = "string", qty = "integer"))
)
bill <- ocr_extract("invoice.png", invoice, offline = TRUE)
bill$total
# [1] 203.57
bill$items
subset(ocr_evidence(bill), review)
```

[Get started](https://cathalbyrnegit.github.io/ocrformulas/get-started.html)
or [write a reusable extraction schema](https://cathalbyrnegit.github.io/ocrformulas/extraction.html).
Labels and geometry determine matches. Check the evidence for ambiguous,
missing or positionally aligned values. Confidence is the OCR line score.

## Review and export

```r
lines <- as.data.frame(doc)
lines[which(lines$review), ]
ocr_text(doc, order = "columns")
writeLines(ocr_markdown(doc), "report.md", useBytes = TRUE)
writeLines(ocr_json(doc), "report.json", useBytes = TRUE)
ocr_csv(doc, "lines.csv")
ocr_searchable_pdf(doc, "report.pdf", "searchable.pdf")
```

The plot shows line and table geometry. Its page argument is a position in
the result. Long tables retain coordinates, line IDs and predicted spans.
Wide tables keep all rows including headers, put multiline cells in one
string and use NA for unoccupied positions. Column order recognizes a clear
two-column gutter. It can misread tables and pages with spanning headings.

Searchable export needs Cairo and the original source. It creates a new
raster PDF with approximate selectable text beneath each image. Different
page sizes share a common canvas. Keep the original for vector graphics,
links and annotations. Treat extracted content as untrusted when rendering
Markdown or importing CSV into spreadsheets.

## Correct scans and manage resources

```r
scan <- ocr_read("scan.png", "ppocr-v5-english", rotation = "auto",
                 deskew = TRUE, batch_size = 8, offline = TRUE)
ocr_cache_info("ppocr-v5-english")
ocr_unload()
```

Automatic rotation tries all four quarter turns and scores recognized
characters weighted by confidence. Set 0, 90, 180 or 270 clockwise for a
known orientation. Deskew estimates up to five degrees from horizontal
ink projections. Both are heuristics. Enabling either forces auto to use
OCR. PDF rendering defaults to 150 DPI. Native Paddle page batching groups
equal-width tensors within each chunk, preserving single-line padding.
The default is one. Some ONNX models only accept one image at a time.

Use `options(ocrformulas.cache = "...")` for a shared artifact directory.
Offline mode requires verified files. Unloading clears in-memory sessions
and dictionaries and keeps downloaded files. Model licenses vary.

## Data-only recipes

With the companion catalogue checked out alongside this repository, run
the following from the package root.

```r
formula <- "../ocr-formulas/recipes/english-document.json"
ocr_install(formula)
result <- ocr_read("../ocr-formulas/fixtures/invoices/invoice.png",
                   formula, offline = TRUE)
ocr_tables(result)
```

Version 1.0 accepts the existing schema 1 and 2 formulas and
[schema 3 recipes](https://github.com/CathalByrneGit/ocr-formulas/tree/main/recipes).
Use `ocr_models()` for the bundled models or set
`options(ocrformulas.catalogue = "../ocr-formulas/formulas")` for external
IDs. Recipe paths work directly. Steps use built-in operations and typed
transitions. New weights with matching interfaces can use JSON alone.
New tensor or decoding contracts still need runtime support. Only use
reviewed local formulas. A checksum cannot protect against someone changing
both a model and its expected hash.

## Verification

The [verification record](https://github.com/CathalByrneGit/ocrformulas/blob/main/VERIFICATION.md) describes the fixtures, tested
versions, timing and limitations. Run `R CMD build .` and
`R CMD check --no-manual ocrformulas_1.1.0.tar.gz` for the offline tests.
