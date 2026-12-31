---
title: Choose a recipe
---

## Separate recognition from extraction

A recognition recipe chooses weights and operations. An extraction schema
maps recognized lines to business fields. You can revise field rules without
downloading weights or running inference again.

| Input | Recipe | Output |
|---|---|---|
| Mixed English PDF | english-document | Embedded or recognized lines and tables |
| Page image | english-page | Lines and pixel boxes |
| English line | english-line | Text and confidence |
| Prepared ink line | ink-line | ASCII text |
| Prepared equation | equation-line | Math text and tokens |
| PDF words or positioned lines | table-layout | Table groups |

## Use an external catalogue

Run from a directory containing a checkout of
[ocr-formulas](https://github.com/CathalByrneGit/ocr-formulas).

```r
library(ocrformulas)
recipe <- "ocr-formulas/recipes/english-document.json"
ocr_validate(recipe)
ocr_install(recipe)
doc <- ocr_read("ocr-formulas/fixtures/invoices/invoice.png", recipe, offline = TRUE)
bill <- ocr_extract(doc, "ocr-formulas/extraction/invoice.json")
```

## Inspect local files

```r
ocr_cache_info(recipe)
ocr_unload()
```

Unloading clears in-memory sessions. Cached files remain on disk. Pin the
catalogue revision when reproducing a run and use only reviewed formulas.
See [model coverage](/models.html) and the
[operation contracts](https://github.com/CathalByrneGit/ocr-formulas/tree/main/recipes).
