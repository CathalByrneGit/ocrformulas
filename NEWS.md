# ocrformulas 1.1.0

- Extract typed records, repeated fields and table rows using local R or JSON schemas.
- Inspect source boxes, raw values, OCR confidence and review status with ocr_evidence().
- Follow the new litedown guides for installation, extraction, review and recipes.

# ocrformulas 1.0.0

The following milestones shipped together in 1.0.0.

- **0.2 usability and recipes** — add schema 3 validation, typed line operations, page mapping, stateful equation decoding and layout recipes. Add text extraction, wide tables, printing, plotting and cache inspection.
- **0.3 document processing** — route mixed PDFs page by page, correct orientation and skew, and support two-column reading order.
- **0.4 performance** — batch equal-width native Paddle recognition inputs, release cached sessions and provide a reproducible benchmark.
- **0.5 exports** — write Markdown, JSON, line CSV and searchable raster PDFs.
- **1.0 stability** — preserve schema 1 and 2 readers and existing defaults, document the API and verification limits, and check packages on Linux, Windows and macOS.

# ocrformulas 0.1.6

- Read and install models directly from a local JSON formula. Supported pipelines use the artifact pins and presets supplied by the formula.

- Add a native Pleias upright-page pipeline for single-pass detection, base printed recognition and table grouping.
- Added native readers for the Myna prepared ASCII line formula and the Pleias printed line formulas.
- Preserve incomplete math and flag it for review. Group PDF words with small vertical offsets.
- Report rejected upright regions and retain recognized lines when the layout limit is exceeded.
- Cache Paddle alphabets and preserve single-pixel RGBA dimensions.

# ocrformulas 0.1.5

- Added 18 PaddleOCR page formulas covering v3 in eleven scripts and v5 and v6 variants. Added a developer parity check against OCRKit.
- Added schema 2 display metadata and optional artifact size checks. `ocr_models()` reports display names and lists formulas supported by the runtime.
- Added support for plain-text PaddleOCR dictionaries and character classes containing multiple code points.
- Made reading order deterministic for boxes with the same left edge.
- Removed the Go bridge and `ocr_build_pleias()`. The `pleias-printed` and `pleias-auto` formulas remain in the catalogue for compatible runtimes.

# ocrformulas 0.1.3

- Added Pleias Math1D and Latin handwriting line readers and LineNet page segmentation.
- Introduced the experimental printed and automatic Pleias profiles through the Go bridge.

# ocrformulas 0.1.2

- Added full-page PaddleOCR for images and scanned PDFs, with line boxes, confidence scores and review flags.

# ocrformulas 0.1.1

- Added two-tier table header reconstruction and inferred row and column spans.

# ocrformulas 0.1.0

- Added the formula catalogue interface, checksum-verified model caching, offline inference, Pleias table grouping and PaddleOCR line recognition.
