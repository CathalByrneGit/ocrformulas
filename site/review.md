---
title: Review and export
---

## Trace a result to the page

Using the [invoice schema](/extraction.html), follow the total back to its source.

```r
audit <- ocr_evidence(bill)
subset(audit, field == "total", select = c(page, line, raw, confidence, x0, y0, x1, y1))
plot(doc, page = 1)
```

Confidence comes from the source line. A highly legible amount can still
belong to the wrong field. Embedded text has no OCR confidence. The plot
uses the position in the result. The audit uses original page numbers.

| Status | Action |
|---|---|
| ok | Check the source if the OCR review flag is set |
| missing | Check the label and page selection. Optional fields may be absent |
| invalid | Inspect the text, date format, decimal convention or bounds |
| ambiguous | Inspect all candidate rows or use a repeated field |
| positional | Check horizontal alignment where the model split header and body columns |
| selected | Confirm the candidate chosen by your resolver |

## Resolve repeated labels

An invoice and a receipt can both have a Total. A scalar with multiple
matches stays missing by default. To retain every amount, use an array.

```r
totals <- ocr_extract(doc, list(totals = ocr_array(
  ocr_field("number", label = c("Total", "Total Due"))
)))
totals$totals
```

A trusted R function passed as `resolve` can choose one candidate by row
number or return NULL to abstain. A local ranking model can use this hook.
Only pass functions you trust. No resolver is loaded from JSON.

## Save both data and evidence

```r
writeLines(ocr_json(bill), "invoice-values.json", useBytes = TRUE)
write.csv(ocr_evidence(bill), "audit.csv", row.names = FALSE)
write.csv(bill$items, "items.csv", row.names = FALSE)
ocr_searchable_pdf(doc, "invoice.png", "searchable.pdf")
```

Treat document text as untrusted when opening CSV files or rendering
Markdown. Keep the original file. Searchable export creates a raster copy
with approximate selectable text, without original vector graphics or links.
