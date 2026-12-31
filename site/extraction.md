---
title: Extract fields and line items
---

Start with the [sample invoice](/get-started.html). A schema says which
values to return and how to recognize them. Pass the same document to
several schemas without running OCR again.

## Describe one record

```r
invoice <- ocr_object(
  number = ocr_field(label = c("Invoice Number", "Invoice No"), pattern = "^INV-"),
  issued = ocr_field("date", label = "Date", format = "%d/%m/%Y"),
  customer = ocr_field(label = "Bill to", position = "below"),
  vat = ocr_field("number", required = FALSE),
  total = ocr_field("number", label = c("Total Due", "Total"), min = 0),
  items = ocr_array(ocr_object(
    sku = "string",
    description = "string",
    quantity = ocr_field("integer", label = "Qty", min = 1),
    amount = "number"
  ))
)
bill <- ocr_extract(doc, invoice)
bill$issued
# [1] "2026-03-12"
bill$items$quantity
# [1] 4 2
```

As in [ellmer’s structured data guide](https://ellmer.tidyverse.org/articles/structured-data.html),
an object holds named fields and an array of objects becomes a data frame.
Here the local matcher uses labels, explicit rules and geometry. A description
can document a field or inform a custom resolver. It does not drive inference.

## Choose the shape

| Schema | R result |
|---|---|
| `ocr_field("string")` | Character value |
| `ocr_field("integer")` | Whole number |
| `ocr_field("number", decimal = ",")` | Double, including amounts such as 1.234,56 |
| `ocr_field("date")` | Date, ISO or day/month/year |
| `ocr_field("boolean")` | Logical, accepting yes/no, true/false and 1/0 |
| `ocr_field("enum", choices = c("open", "paid"))` | Factor |
| `ocr_array(ocr_field(label = "Reference"))` | Vector in page and line order |
| `ocr_array(ocr_object(sku = "string", amount = "number"))` | One row per matching table record |

## Match labels carefully

A field named `invoice_number` defaults to the label “invoice number”.
Matching ignores case. Use aliases for other wordings. The matcher tries
inline values, nearby text to the right, then aligned text below. Restrict
`position` for busy layouts. “Bill to” identifies the customer. A supplier
without a label needs another source of evidence.

A regular expression in `pattern` checks the trimmed text before conversion.
Bounds apply after conversion. Always specify an unambiguous date format
when processing invoices from different regions.

## Keep missing values honest

```r
audit <- ocr_evidence(bill)
subset(audit, review)
if (!anyNA(c(bill$vat, bill$total, bill$items$amount))) {
  stopifnot(abs(sum(bill$items$amount) + bill$vat - bill$total) < 0.01)
}
```

Missing scalars become typed NA values. Optional missing fields still appear
in the evidence. Invalid values and multiple matches require review.
A missing array has zero entries. Check the [review guide](/review.html)
before using totals for decisions.

## Reuse a JSON schema

```r
download.file(paste0(base, "extraction/invoice.json"), "invoice.json", mode = "wb")
bill <- ocr_extract(doc, "invoice.json")
ocr_json(bill)
```

The [invoice schema](https://github.com/CathalByrneGit/ocr-formulas/blob/main/extraction/invoice.json)
uses the same rules as R. It is an extraction specification, separate from the
[recipe](/recipes.html) that recognizes the document.

## Function reference

- [ocr_object()](/manual/ocr-object.html) groups fields into a record.
- [ocr_field()](/manual/ocr-field.html) sets the type and matching rules.
- [ocr_array()](/manual/ocr-array.html) collects repeated values or rows.
- [ocr_extract()](/manual/ocr-extract.html) applies the schema.
- [ocr_evidence()](/manual/ocr-evidence.html) traces each value to its source.
