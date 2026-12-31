# ocrformulas

See [NEWS.md](NEWS.md) for release history.
See the [documentation site](https://cathalbyrnegit.github.io/ocrformulas/) for the API reference and current catalogue.

Run document models locally from R. [ocr-formulas](https://github.com/CathalByrneGit/ocr-formulas) owns the model catalogue, artifact pins, presets and verification records. This package implements the supported pipelines through onnxr. Its bundled snapshot supports existing callers and offline discovery.

## Quick start

Install the package and ONNX Runtime.

```r
install.packages(c("digest", "jsonlite", "onnxr", "pdftools", "png", "remotes"))
onnxr::onnx_install()
remotes::install_github("CathalByrneGit/ocrformulas")
library(ocrformulas)
ocr_models()
```

Select a catalogue entry by ID or pass the path to a formula directly:

```r
formula <- "ocr-formulas/formulas/ppocr-v6-tiny.json"
ocr_install(formula)
result <- ocr_read("page.png", model = formula, offline = TRUE)
```

Set `options(ocrformulas.catalogue = "ocr-formulas/formulas")` to resolve IDs against a catalogue checkout. New formulas for supported pipelines can be used without a package release. A new pipeline needs an implementation when it uses different preprocessing, tensor interfaces or decoding.

See the [catalogue guide](https://github.com/CathalByrneGit/ocr-formulas/blob/main/r-usage.md) for model-specific inputs, outputs and examples.

Use options(ocrformulas.cache="...") for a shared artifact directory.
Only point options(ocrformulas.catalogue="...") at reviewed local formulas.
Hashes protect against corrupt downloads. A malicious catalogue could replace
both the model and hash. Model sessions stay in memory until R exits.

## Development

From this repository root, install the package, prefetch `pleias-tables`, `ppocr-v5-english-line`, `ppocr-v5-english` and `pleias-math-line`, then
run source("tools/verify.R") with ocr-formulas checked out alongside it.
Run R CMD build and R CMD check --no-manual on the source archive.
Tested on Linux x86-64, R 4.5.0, onnxr 0.1.2 (fcbcac0), ORT 1.25.1.
Replace the placeholder maintainer address before publication.

## Experimental line recipes for 0.2.0

The companion catalogue’s design/recipes branch contains two self-contained
schema 3 formulas in recipes/. Use the development version of this package.

```r
formula <- "../ocr-formulas/recipes/english-line.json"
ocr_install(formula)
ocr_read("../ocr-formulas/fixtures/line.png", formula, offline = TRUE)
```

With both recipes cached, run `source("tools/recipe-demo.R")` from this
package root to compare both readers with their legacy equivalents.
Only use trusted formulas. The compiler checks operation types and parameters.
Model compatibility and output shapes still require inference tests.
