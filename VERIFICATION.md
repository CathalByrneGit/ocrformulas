# Verification for 1.0.0

Real CPU inference used Linux x86-64, R 4.5.0, onnxr 0.1.2 and ONNX
Runtime 1.25.1. CI runs package checks without model downloads on Linux,
Windows and macOS. These checks cover different things.

| Fixture | Observed result |
|---|---|
| Four Rel2 fixtures | Five tables. All reference groups matched. Maximum tensor error below 0.0004. |
| Invoice and nested invoice | All 14 and 15 expected substrings found in PNGs and raster PDFs in reverse order. |
| English line | Exact Invoice 12345, confidence 0.9739674 |
| Math1D | Exact `$$x+2=42$$`, confidence 0.9321274 |
| Myna and two Pleias printed line formulas | Reference text and confidence within 0.00001 |
| Upright Pleias | Invoice table text and row and column assignments matched for PNG and scanned PDF. |
| Mixed two-page PDF | Native and raster pages routed correctly. Recipe matched auto. Both strings extracted from a searchable copy. |
| Rotated invoice | Automatic orientation corrected a 90 degree turn. |

A single warm CPU timing per configuration measured the following.
Batch size eight and one gave identical text and confidence for both pages.

| Fixture | Lines | Batch 1 (s) | Batch 8 (s) |
|---|---:|---:|---:|
| Invoice | 23 | 1.751 | 1.496 |
| Nested | 32 | 1.531 | 1.523 |

Substring coverage is a regression check. It cannot establish character
accuracy on unseen documents. Session load, page size, device and model all
affect speed. Review important values against the original. Table grouping
is limited to 2048 lines. Header resolution covers paired two-tier headers.
Handwriting and math require prepared crops. Whole-document Python profiles
are outside the supported R recipe sequences.

## Reproduce

From the R package root, with the sibling catalogue at the corresponding
release revision and optional PNG and PDF packages installed, run the
following in R. Only prefetch requires network access.

```r
library(ocrformulas)
root <- "../ocr-formulas"
for (path in list.files(file.path(root,"recipes"),"[.]json$",full.names=TRUE))
  ocr_install(path)
for (id in c("pleias-upright-page","pleias-printed-line","pleias-extended-printed-line"))
  ocr_install(file.path(root,"formulas",paste0(id,".json")))
for (script in c("verify","recipe-demo","verify-document","benchmark"))
  source(file.path("tools",paste0(script,".R")),local=new.env())
setwd("../ocr-formulas")
source("tools/verify-line-formulas.R")
source("tools/verify-pleias-upright.R")
```
