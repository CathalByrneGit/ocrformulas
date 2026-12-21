# Run from the package root with an ocr-formulas checkout as the argument.
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L)
catalogue <- normalizePath(args[[1]], mustWork = TRUE)
revision <- system2("git", c("-C", shQuote(catalogue), "rev-parse", "HEAD"), stdout = TRUE)
stopifnot(length(revision) == 1L, grepl("^[0-9a-f]{40}$", revision))
base <- paste0("https://github.com/CathalByrneGit/ocr-formulas/blob/", revision)
options(ocrformulas.catalogue = file.path(catalogue, "formulas"))
models <- ocrformulas::ocr_models()
stopifnot(is.data.frame(models), nrow(models) > 0L)
link <- function(id, folder) {
  sprintf("[%s](%s/%s/%s.json)", id, base, folder, id)
}
rows <- sprintf("| %s | `%s` | %s |", link(models$model, "formulas"),
                models$pipeline, models$version)
other <- setdiff(tools::file_path_sans_ext(list.files(getOption("ocrformulas.catalogue"),
                                                     pattern = "[.]json$")), models$model)
references <- tools::file_path_sans_ext(list.files(file.path(catalogue, "reference"),
                                                   pattern = "[.]json$"))
writeLines(c(
  "# Models",
  "",
  sprintf("Catalogue revision [`%s`](%s).", substr(revision, 1, 7), base),
  "",
  "These formulas can run through the R engine. Clone the catalogue and pass a",
  "formula path to `ocr_install()` and `ocr_read()`. Installation fetches the",
  "selected model artifacts and verifies their checksums.",
  "",
  "```r",
  'formula <- "ocr-formulas/formulas/ppocr-v6-tiny.json"',
  "ocrformulas::ocr_install(formula)",
  'result <- ocrformulas::ocr_read("page.png", model = formula, offline = TRUE)',
  "```",
  "",
  "| Formula | Pipeline | Formula version |",
  "| --- | --- | --- |",
  rows,
  "",
  "## Other runtimes and reference bundles",
  "",
  "These entries cover other runtimes or upstream reference artifacts.",
  "",
  paste0("- ", c(link(other, "formulas"), link(references, "reference"))),
  "",
  sprintf("See the [model trials](%s/model-trials.md) and [usage guide](%s/r-usage.md).",
          base, base)
), "site/models.md")
