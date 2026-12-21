# ocrformulas 0.1.5

Run document models locally from R. [ocr-formulas](https://github.com/CathalByrneGit/ocr-formulas) owns the model catalogue, artifact pins, presets and verification records. This package implements the supported pipelines through onnxr. Its bundled snapshot supports existing callers and offline discovery.

Select a catalogue entry by ID or pass the path to a formula directly:

```r
formula <- "ocr-formulas/formulas/ppocr-v6-tiny.json"
ocr_install(formula)
result <- ocr_read("page.png", model = formula, offline = TRUE)
```

Set `options(ocrformulas.catalogue = "ocr-formulas/formulas")` to resolve IDs against a catalogue checkout. New formulas for supported pipelines can be used without a package release. A new pipeline needs an implementation when it uses different preprocessing, tensor interfaces or decoding.

## Quick start

From the directory containing the package archive, in R:

```r
install.packages(c("digest", "jsonlite", "onnxr", "pdftools", "png"))
onnxr::onnx_install()
install.packages("ocrformulas_0.1.5.tar.gz", repos=NULL, type="source")
library(ocrformulas)
ocr_models()
ocr_install("pleias-tables")
ocr_install("ppocr-v5-english-line")
ocr_install("ppocr-v6-tiny")
```

With a compatible ONNX Runtime installed and models cached, stay offline:

```r
doc <- ocr_read("AIM_Stats_Report_060525.pdf", pages=8, offline=TRUE)
lines <- ocr_tables(doc)[[1]]
# A simple rectangular table with one line per cell
stopifnot(all(table(lines$row,lines$column)==1))
grid <- matrix(lines$text[order(lines$row,lines$column)],
               ncol=max(lines$column),byrow=TRUE)
print(grid)

ocr_read("ocr-formulas/fixtures/line.png", "ppocr-v5-english-line",
         preset="strict", offline=TRUE)$text
```

Pleias accepts a digital PDF or a data frame of text, x0, y0, x1, y1
with width and height in the same units. Coordinates increase right and down.
Each output line retains its box, one-based row, column and cell groups,
header flag and zero-based span classes. Group IDs follow model traversal.
Multiple lines may occupy a cell. Check spans before flattening. Blank or
image-only PDF pages warn and return no tables. Limit 2048 lines per page.
PDF word clustering is heuristic. The 16 image features are zero-filled.

The Paddle line model accepts a single horizontal line crop as PNG or numeric pixels in
[0,1]. It returns text, mean selected CTC probability and a review flag.
The probability is uncalibrated. Use the page model below for detection.
The strict preset raises the review threshold. For Pleias it raises the
grouping threshold. See ocr_info() for the actual settings.

Use options(ocrformulas.cache="...") for a shared artifact directory.
Only point options(ocrformulas.catalogue="...") at reviewed local formulas.
Hashes protect against corrupt downloads. A malicious catalogue could replace
both the model and hash. Model sessions stay in memory until R exits.

## Development

From this repository root, install the package, prefetch the original three models, then
run source("tools/verify.R") with ocr-formulas checked out alongside it.
Run R CMD build and R CMD check --no-manual on the source archive.
Tested on Linux x86-64, R 4.5.0, onnxr 0.1.2 (fcbcac0), ORT 1.25.1.
Replace the placeholder maintainer address before publication.

## PaddleOCR models in 0.1.5

The catalogue now holds the 18 PaddleOCR page models that OCRKit, the Go
runtime that also reads ocr-formulas, offers: v3 in eleven scripts, and v5
and v6. All run paddle-page-v1, and R and OCRKit return the same lines,
boxes and confidences (`tools/paddle-parity/run.sh`, a developer check
that needs Go and is left out of the package build, runs R's networks on
goonnx to compare). ocr_models() gains a `name` column
("PaddleOCR v6 · Tiny") and lists only formulas whose pipeline this
package implements.

```r
ocr_install("ppocr-v6-tiny")
ocr_read("scanned.png", "ppocr-v6-tiny", offline=TRUE)$pages[[1]]$lines
```

* Formulas may be schema 2: an optional `display` block and artifact
  `size`, which downloads now check.
* A Paddle character list may be a dictionary `.txt` (one class per line)
  as well as an `inference.yml`, and a class may be several code points,
  such as a flag emoji.
* Lines on one row that start at the same left edge are now ordered by top,
  right, then bottom edge, so the order no longer depends on detection order.
* The package no longer needs Go. The pleias-printed and pleias-auto
  profiles, which ran OCRKit's Go engine through a native bridge, are
  removed with ocr_build_pleias(). Their formulas stay in the catalogue;
  ocr_models() leaves them out and ocr_info() refuses them. For printed
  documents, read the page with a Paddle model and group tables with
  pleias-tables, as in the full-page example below.

## Two-tier headers in 0.1.1

The R reader separates a collapsed first header row when distinct parent
cells sit above and within 20% of the midpoint (relative to column spacing)
of two adjacent child labels. It reports row_span and column_span in grid
units, including standalone labels spanning both tiers. A value of one is
the default when no such pattern is resolved. These fields do not cover
arbitrary merged cells. Raw model span classes remain unchanged.

## Full-page English OCR in 0.1.2

```r
doc <- ocr_read("scanned.pdf", "ppocr-v5-english", pages=1:2, offline=TRUE)
p <- doc$pages[[1]]
p$lines
subset(p$lines, review)

# Optional table grouping with the separately installed Pleias model
if (nrow(p$lines)) {
  layout <- ocr_read(p$lines, width=p$width, height=p$height, offline=TRUE)
  print(ocr_tables(layout))
}
```

The page model also accepts a PNG or numeric image without pages. PDFs
render at 150 DPI. Boxes use zero-based pixel edges from the top left,
with exclusive right and bottom edges. Each page contains its pixel width,
height, page number and recognised lines. The review flag uses the recognition
threshold. Strict increases it to 0.9. Empty pages yield zero lines.
The detector uses axis-aligned crops and approximate row ordering. Use
upright scans. Dense pages, rotation and complex columns can reduce accuracy.

## Pleias line readers and handwriting pages

Two line readers take one line each. Prepare grayscale crops
before calling ocr_read. The maths reader expects a 96-pixel high line
(width 16–2048), the Latin handwriting reader a padded 64-pixel high line
(width 8–4096). Neither performs page segmentation or formula selection.

```r
ocr_install("pleias-math-line")
ocr_read("equation.png", "pleias-math-line", offline=TRUE)$text
ocr_install("pleias-handwriting-line")
ocr_read("handwriting.png", "pleias-handwriting-line", offline=TRUE)$text
```

`ocr_read(input, "pleias-handwriting")` reads a page with LineNet and the
Latin handwriting reader. Test real manuscripts before relying on it.

Run source("tools/compare-pleias.R") from the package root after installation
and caching. The sibling catalogue contains comparison fixtures. Regenerate
them for review with python tools/pleias_reference.py SNAPSHOT OUTPUT using
the trusted upstream Python checkout, NumPy, OpenCV, Pillow and ONNX Runtime.
The script checks snapshot files against the catalogue's reference lock.
