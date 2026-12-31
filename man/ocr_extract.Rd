\name{ocr_extract}
\alias{ocr_extract}
\alias{ocr_evidence}
\alias{ocr_field}
\alias{ocr_object}
\alias{ocr_array}
\title{Extract typed fields and repeated rows from a document}
\description{Apply a reusable schema to recognized lines and tables. Inspect the
source coordinates and status of each value separately with ocr_evidence.}
\usage{
ocr_extract(input, schema, model = "auto", ..., resolve = NULL)
ocr_evidence(result)
ocr_object(...)
ocr_array(item, required = TRUE)
ocr_field(type = "string", label = NULL, description = NULL, required = TRUE,
          position = "auto", pattern = NULL, format = NULL, decimal = ".",
          choices = NULL, min = NULL, max = NULL)
}
\arguments{
\item{input}{A document returned by ocr_read, or an input accepted by the selected document reader.}
\item{schema}{A named list of field specifications, an object or array of objects,
or a path to a local JSON file containing one of these.}
\item{model}{Model passed to ocr_read for new inputs.}
\item{...}{Arguments to ocr_read for new inputs, or named properties for ocr_object.}
\item{resolve}{Optional trusted R function taking a field specification, candidate
evidence data frame and document. Return a single candidate row index or NULL
to abstain. Called only for ambiguous scalar labels.}
\item{result}{An unmodified result of ocr_extract.}
\item{item}{A scalar field for repeated labels or an object of scalar columns
for matching table rows.}
\item{required}{If TRUE, request review when absent. Missing values are never invented.}
\item{type}{One of string, integer, number, boolean, date or enum. Character,
numeric and logical are supported as lowercase aliases.}
\item{label}{Literal case-insensitive label or vector of alternatives.
Defaults to the field name with underscores replaced by spaces.}
\item{description}{Optional context for a custom resolver.}
\item{position}{Use auto for inline, right, then below, or select just one of these positions.}
\item{pattern}{Optional Perl-compatible regular expression tested on the trimmed raw value.}
\item{format}{Exact date format for strptime. Defaults to ISO or day/month/year with slashes.}
\item{decimal}{Decimal point or comma. The other separator groups thousands.}
\item{choices}{Allowed enum strings. Matching ignores case.}
\item{min, max}{Inclusive numeric bounds.}
}
\details{Field names must start with a letter or underscore and contain letters,
digits or underscores. Named objects can nest. Tables match literal first-row
headings. Matching a single heading can include a table. When a complete row
has different column IDs from the headers, extraction uses horizontal order
and marks the values positional. Inspect those rows before use. The shorthand
"table" returns all wide tables without type conversion.

Repeated scalar labels produce an ambiguous status and a typed missing value
unless resolved explicitly. Arrays collect matches across pages. Dates and
numbers use strict parsing. Boolean fields accept true/false, yes/no or 1/0.
Use trusted schemas, especially when supplying regex patterns.}
\value{An object becomes a named list. An array of scalars becomes a vector
and an array of objects becomes a data frame. Absent arrays have length or
row count zero. Missing or invalid scalar values become typed NA values.
ocr_evidence returns a data frame with field path, status, review flag,
page number, line index, raw value, source recognition confidence and box.
Embedded text may lack confidence. The score is not a probability that the
field is correct. The constructors return data-only schema lists.}
\examples{
invoice <- ocr_object(
  number = ocr_field(label = "Invoice No"),
  total = ocr_field("number", label = "Total Due", min = 0),
  items = ocr_array(ocr_object(sku = "string", qty = "integer"))
)
\dontrun{
bill <- ocr_extract("invoice.png", invoice, offline = TRUE)
ocr_evidence(bill)
}
}
\seealso{\code{\link{ocr_read}}, \code{\link{ocr_json}}}
