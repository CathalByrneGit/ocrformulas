\name{ocrformulas}
\alias{ocrformulas}
\alias{ocr_validate}
\alias{ocr_info}
\alias{ocr_models}
\alias{ocr_install}
\alias{ocr_read}
\alias{ocr_tables}
\title{Local model catalogue and document inference}
\description{Read versioned JSON formulas and run experimental CPU pipelines.}
\usage{
ocr_models()
ocr_info(model = "pleias-tables")
ocr_validate(path)
ocr_install(model = "pleias-tables", offline = FALSE)
ocr_read(input, model = "pleias-tables", preset = "default",
         pages = NULL, width = NULL, height = NULL, offline = FALSE,
         dpi = 150, rotation = 0, deskew = FALSE, batch_size = 1L)
ocr_tables(result, format = c("long", "wide"))
}
\arguments{
\item{model}{Formula ID returned by ocr_models or a path to a local JSON formula.}
\item{path}{Local formula JSON file.}
\item{offline}{Require checksum-verified cached model files.}
\item{input}{PDF path or data frame with character text and numeric x0, y0, x1, y1
from top left for Pleias. For Paddle, a cropped line or full page PNG path, grayscale matrix
or RGB array of values between zero and one.}
\item{preset}{Named settings controlling group membership or line review.}
\item{pages}{Optional one-based PDF page numbers.}
\item{width,height}{Page dimensions for positioned text, in box units.}
\item{dpi}{PDF render resolution, 36 to 600 dots per inch.}
\item{rotation}{Clockwise degrees (0, 90, 180 or 270), or "auto" to score four orientations.}
\item{deskew}{Estimate and correct up to five degrees of tilt on raster pages.}
\item{batch_size}{Number of detected crops per group for native Paddle page readers, 1 to 64.}
\item{format}{Long source lines or wide character grids with merged text and missing cells.}
\item{result}{Pleias document returned by ocr_read.}
}
\value{A catalogue data frame, formula list (invisible for validation), named
artifact paths for installation, or a document with pages and line groups.
Paddle page mode also accepts scanned PDFs and returns document pages with pixel boxes at the chosen DPI. Paddle line mode returns text, confidence, review flag and provenance. ocr_tables
returns a list of long data frames with one row per source line.
Upright Pleias pages include a \code{rejected} data frame with coordinates, a review flag and a reason for each skipped crop or empty recognition. These pages warn and return lines without tables above 2048 recognized lines. Math lines preserve unfinished expressions and flag them for review.}
\details{Use model "auto" in ocr_read for mixed documents. It reads nonempty embedded
PDF text, otherwise uses ppocr-v5-english, then groups tables with pleias-tables.
Install both models separately for offline operation. Requesting rotation or
deskew forces raster processing. Coordinates refer to the corrected page, in
PDF points for embedded text and pixels for scanned pages. Raster controls
apply only to page readers. Formula paths also accept schema 3 recipes with
built-in typed operations. See the catalogue recipes directory for examples.

Set options ocrformulas.catalogue and ocrformulas.cache to local
directories. Model files download from Hugging Face when missing unless offline.
The pleias-tables profile uses embedded text and geometry only.
Every profile runs in R through onnxr. Catalogue formulas whose pipeline
this package does not implement, such as pleias-printed and pleias-auto, are
not listed by ocr_models and are refused by ocr_info. The pleias-math-line and
pleias-handwriting-line profiles take prepared crops of heights 96
and 64 pixels respectively and return text and confidence. The pleias-handwriting profile reads pages using LineNet. Span classes are raw predictions. The row_span and column_span fields default to one and describe inferred two-tier headers over pairs of columns.}
\examples{
ocr_models()
ocr_info()$presets
}
