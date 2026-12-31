\name{ocr_text}
\alias{ocr_text}
\alias{ocr_markdown}
\alias{ocr_csv}
\alias{ocr_json}
\alias{ocr_searchable_pdf}
\alias{ocr_cache_info}
\alias{ocr_unload}
\alias{plot.ocr_document}
\alias{print.ocr_document}
\alias{as.data.frame.ocr_document}
\title{Inspect, export and manage local OCR results}
\usage{
ocr_text(result, order = c("rows", "columns"))
ocr_markdown(result)
ocr_json(result)
ocr_csv(result, file)
ocr_searchable_pdf(result, input, file)
ocr_cache_info(model = "pleias-tables")
ocr_unload()
\method{print}{ocr_document}(x, ...)
\method{plot}{ocr_document}(x, page = 1L, ...)
\method{as.data.frame}{ocr_document}(x, row.names = NULL, optional = FALSE, ...)
}
\arguments{
\item{result, x}{A document returned by ocr_read. Text, Markdown and JSON also accept line results. JSON also accepts extracted values and omits their audit metadata.}
\item{order}{Use model order or try a single clear vertical gutter, reading left then right.}
\item{file}{A file path. CSV overwrites existing files. PDF requires a new path.}
\item{input}{Original source PDF, PNG or image array used for recognition.}
\item{model}{Model identifier or local formula path.}
\item{page}{One-based position in the result.}
\item{row.names, optional}{Reserved for the data frame generic.}
\item{...}{Additional plot parameters, ignored by other methods.}
}
\description{Read recognized lines, inspect bounding boxes and tables, export results or
check cached artifacts. The plot uses green for lines, orange for review, red
for rejected regions and blue for tables.}
\details{Searchable export uses Cairo, rasterizes the original pages, and places
selectable text underneath. Page sizes are fit to a common canvas. Positions
are approximate. Annotations, original vector graphics, links and accessibility
metadata are not preserved. CSV contains source lines, including any spreadsheet
formulas in the input. Import untrusted text as plain strings.
Markdown includes recognized text as supplied, so sanitize it before rendering
untrusted input as HTML. Cache inspection verifies SHA-256 without downloading.
Unloading releases package references to sessions and dictionaries, leaving
disk files untouched. Native memory reclamation depends on garbage collection.}
\value{Text returns one string per page. Markdown and JSON return a single
string. File writers return the path invisibly. Cache inspection returns
a data frame, and unloading returns an invisible entry count. Printing and
plotting return the document invisibly. Conversion to a data frame returns
source lines with page numbers and available confidence and review fields.}
