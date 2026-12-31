# Paint the original raster over positioned selectable text. Use a common
# canvas and letterbox pages of different sizes without stretching them.
#' Create a searchable raster PDF
#'
#' Place selectable text underneath rendered page images. Use the same input
#' that produced the document.
#'
#' Requires Cairo. Text positions are approximate. Different page sizes share a
#' common canvas. Keep the original for vector graphics, annotations, links and
#' accessibility metadata.
#'
#' @param result An OCR document from [ocr_read()].
#' @param input Original PDF, PNG or image array used for recognition.
#' @param file A new output path. Existing files are refused.
#' @returns The new PDF path, invisibly.
#' @seealso [ocr_read()], [ocr_text()]
#' @export
#' @examples
#' \dontrun{
#' doc <- ocr_read("invoice.png", "auto", offline = TRUE)
#' ocr_searchable_pdf(doc, "invoice.png", "searchable.pdf")
#' }
ocr_searchable_pdf <- function(result,input,file) {
  stopifnot(inherits(result,"ocr_document"),text1(file),length(result$pages)>0)
  if (file.exists(file)) stop("Choose a new output file")
  if (!capabilities("cairo")) stop("Searchable PDF export requires Cairo")
  if (is_pdf(input) && !requireNamespace("pdftools",quietly=TRUE)) stop("Install pdftools")
  inches <- function(p) c(p$width,p$height)/if(is.null(p$dpi)) 72 else p$dpi
  size <- Reduce(pmax,lapply(result$pages,inches))
  tmp <- tempfile(tmpdir=dirname(file),fileext=".pdf")
  on.exit(unlink(tmp))
  grDevices::cairo_pdf(tmp,width=size[1],height=size[2],onefile=TRUE)
  tryCatch(for (p in result$pages) {
    img <- page_image(input,p$page,if(is.null(p$dpi)) 150 else p$dpi)
    if (!is.null(p$rotation)) img <- turn_image(turn_image(img,p$rotation),p$skew)
    if (abs(ncol(img)/nrow(img)-p$width/p$height)>.01)
      stop("Page aspect ratio does not match the source")
    grid::grid.newpage()
    extent <- inches(p)/size
    grid::pushViewport(grid::viewport(width=extent[1],height=extent[2]))
    d <- p$lines
    for (i in which(nzchar(d$text))) {
      pt <- (d$y1[i]-d$y0[i])/p$height*inches(p)[2]*72*.85
      grid::grid.text(d$text[i],x=d$x0[i]/p$width,
                      y=1-(d$y0[i]+d$y1[i])/(2*p$height),just=c("left","centre"),
                      gp=grid::gpar(fontsize=pt))
    }
    grid::grid.raster(img,width=1,height=1,interpolate=FALSE)
    grid::popViewport()
  },finally=grDevices::dev.off())
  if (!file.copy(tmp,file,overwrite=FALSE)) stop("Could not save PDF")
  invisible(file)
}
