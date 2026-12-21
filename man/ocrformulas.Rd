\name{ocrformulas}
\alias{ocrformulas}
\alias{ocr_validate}
\alias{ocr_info}
\alias{ocr_models}
\alias{ocr_build_pleias}
\alias{ocr_install}
\alias{ocr_read}
\alias{ocr_tables}
\title{Local model catalogue and document inference}
\description{Read versioned JSON formulas and run experimental CPU pipelines.}
\usage{
ocr_models()
ocr_build_pleias(go = Sys.which("go"))
ocr_info(model = "pleias-tables")
ocr_validate(path)
ocr_install(model = "pleias-tables", offline = FALSE)
ocr_read(input, model = "pleias-tables", preset = "default",
         pages = NULL, width = NULL, height = NULL, offline = FALSE)
ocr_tables(result)
}
\arguments{
\item{go}{Go compiler command for the optional native OCRKit build.}
\item{model}{Formula ID returned by ocr_models.}
\item{path}{Local formula JSON file.}
\item{offline}{Require checksum-verified cached model files.}
\item{input}{PDF path or data frame with character text and numeric x0, y0, x1, y1
from top left for Pleias. For Paddle, a cropped line or full page PNG path, grayscale matrix
or RGB array of values between zero and one.}
\item{preset}{Named settings controlling group membership or line review.}
\item{pages}{Optional one-based PDF page numbers.}
\item{width,height}{Page dimensions for positioned text, in box units.}
\item{result}{Pleias document returned by ocr_read.}
}
\value{A catalogue data frame, formula list (invisible for validation), named
artifact paths for installation, or a document with pages and line groups.
Paddle page mode also accepts scanned PDFs and returns document pages with pixel boxes at 150 DPI. Paddle line mode returns text, confidence, review flag and provenance. ocr_tables
returns a list of long data frames with one row per source line for
pleias-tables or per cell for pleias-printed. The build helper invisibly
returns the shared library path.}
\details{Set options ocrformulas.catalogue and ocrformulas.cache to local
directories. Model files download from Hugging Face when missing unless offline.
The pleias-tables profile uses embedded text and geometry only.
The optional pleias-printed profile uses OCRKit on PNG, numeric image or
PDF pages and returns Markdown, elements, lines and tables. Run
ocr_build_pleias once with Go and a C compiler before using this profile.
This downloads Go modules if needed. The pleias-math-line and
pleias-handwriting-line profiles take prepared crops of heights 96
and 64 pixels respectively and return text and confidence. The pleias-handwriting profile reads pages using LineNet. The pleias-auto profile adds optional specialist readings to upright printed lines and preserves the printed layout. It requires the same build as pleias-printed. Span classes are raw predictions. The row_span and column_span fields default to one and describe inferred two-tier headers over pairs of columns.}
\examples{
ocr_models()
ocr_info()$presets
}
