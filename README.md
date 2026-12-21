# ocrformulas 0.1.5

Run document model components locally from R. All profiles are experimental.
The bundled registry is a snapshot of the sibling catalogue repository,
[ocr-formulas](https://github.com/CathalByrneGit/ocr-formulas). This repository
is the R package that reads it.
The optional printed and automatic Pleias readers need Go at build time. No Python or model server is required for inference.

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
ocr_install("ppocr-v5-english")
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
boxes and confidences (`tools/paddle-parity/run.sh` checks this, running
R's networks on goonnx). ocr_models() gains a `name` column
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

## Native bridge update in 0.1.4

The Pleias bridge now pins OCRKit a3d5d21 (main, the commit for its v0.1.0 tag) and goonnx b854f15,
which reuse tensor buffers. Results are byte-identical to 0.1.3 on the
catalogue fixtures. The pleias-tables formula now pins the same upstream
revision as the other Pleias formulas (0.1.1, same file hashes).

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

## Pleias printed documents (0.1.3, experimental)

This reader uses the native OCRKit engine in process via a Go shared library.
For the one-time build, install Go 1.27.5 or newer and a C compiler with
cgo support. The build downloads pinned Go modules. Tested on Linux x86-64.
The other models require no Go toolchain. Python is only for regenerating
developer reference outputs.

```r
library(ocrformulas)
ocr_build_pleias()
ocr_install("pleias-printed")
doc <- ocr_read("report.pdf", "pleias-printed", pages=8, offline=TRUE)
cat(doc$pages[[1]]$markdown)
ocr_tables(doc)
```

Input formats match the Paddle page reader. Output includes pixel line boxes,
rotation, Markdown, upstream-style elements (0–1000 coordinates) and cells
with one-based row and column indices. The preset threshold flags lines for
review. It does not modify the upstream recognition settings. Each page is
temporarily encoded as PNG and the native result as JSON. The engine is
reused in the same R process. Set options(ocrformulas.runtime=...) before
building to choose a writable library directory. The library name includes
a digest of the Go sources, so a package update that changes the pinned
OCRKit version asks for ocr_build_pleias() again.

The printed profile handles orientation, detection, script routing, print
recognition and layout. It does not automatically invoke specialist readers.
In particular, full upstream Pleias can interpret currency as mathematical
notation and reorder blocks differently. The name pleias remains reserved.

Two independent line readers use onnxr directly. Prepare grayscale crops
before calling ocr_read. The maths reader expects a 96-pixel high line
(width 16–2048), the Latin handwriting reader a padded 64-pixel high line
(width 8–4096). Neither performs page segmentation or formula selection.

```r
ocr_install("pleias-math-line")
ocr_read("equation.png", "pleias-math-line", offline=TRUE)$text
ocr_install("pleias-handwriting-line")
ocr_read("handwriting.png", "pleias-handwriting-line", offline=TRUE)$text
```

Run source("tools/compare-pleias.R") from the package root after installation
and caching. The sibling catalogue contains comparison fixtures. Regenerate
them for review with python tools/pleias_reference.py SNAPSHOT OUTPUT using
the trusted upstream Python checkout, NumPy, OpenCV, Pillow and ONNX Runtime.
The script checks snapshot files against the catalogue's reference lock.

## Automatic specialist review

```r
ocr_build_pleias()
ocr_install("pleias-auto")
result <- ocr_read("report.pdf", "pleias-auto", pages=8, offline=TRUE)
page <- result$pages[[1]]
if (is.list(page$routing)) subset(page$lines, review)
```

This experimental profile pins all 14 models and 7 supporting files at
the macrox revision. It uses the printed layout first. A second R pass
routes the resulting upright lines, runs the Latin handwriting reader
or Math1D with learned preselection and acceptance gates, and flags
disagreements in lines$review. See alternative, specialist and
alternative_confidence. A handwritten page vote also returns LineNet results
in page$handwriting. Rotated or empty pages skip this second pass.
To explicitly run LineNet and Latin recognition alone use
ocr_read(input, "pleias-handwriting"). That profile needs no Go.

This differs from upstream default Pleias. Specialist output is advisory
and does not rewrite printed lines, tables, reading order or Markdown.
The router sees recognised lines instead of all initial detections. Crops
are rectangular, and the reader does not splice LaTeX into prose. Test
real manuscripts before relying on handwriting results. See the catalogue
verification report for exact comparison scope.
