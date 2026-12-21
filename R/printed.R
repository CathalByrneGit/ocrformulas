# The library name includes a digest of the Go sources, so changing go.mod,
# go.sum or main.go rebuilds it even when the package version stays the same.
bridge_path <- function() {
  src <- system.file("pleias",package="ocrformulas",mustWork=TRUE)
  sums <- vapply(c("go.mod","go.sum","main.go"),function(f)
    digest::digest(file=file.path(src,f),algo="sha256"),character(1))
  key <- substr(digest::digest(paste(sums,collapse=""),algo="sha256",serialize=FALSE),1,12)
  file.path(getOption("ocrformulas.runtime",tools::R_user_dir("ocrformulas","data")),
            paste0("pleias-",utils::packageVersion("ocrformulas"),"-",key,"-",
                   R.version$platform,.Platform$dynlib.ext))
}

ocr_build_pleias <- function(go=Sys.which("go")) {
  if (!nzchar(go)) stop("Install Go 1.27.5 or newer and a C compiler")
  dest <- bridge_path()
  if (file.exists(dest)) return(invisible(dest))
  dir.create(dirname(dest),recursive=TRUE,showWarnings=FALSE)
  src <- system.file("pleias",package="ocrformulas",mustWork=TRUE)
  build <- tempfile(tmpdir=normalizePath(dirname(dest)))
  dir.create(build)
  on.exit(unlink(build,recursive=TRUE))
  target <- file.path(build,basename(dest))
  status <- system2(go,c("build","-C",shQuote(src),"-buildvcs=false","-mod=readonly","-buildmode=c-shared",
                         "-o",shQuote(target),"."),env=c("CGO_ENABLED=1","GOWORK=off"))
  if (status!=0 || !file.rename(target,dest)) stop("Pleias native build failed")
  invisible(dest)
}

pleias_symbol <- function() {
  path <- bridge_path()
  if (!file.exists(path)) stop("Build the native reader once with ocr_build_pleias()")
  key <- normalizePath(path)
  if (is.null(sessions[[key]])) {
    dll <- dyn.load(key)
    sessions[[key]] <- getNativeSymbolInfo("OCRFormulasRead",dll)
  }
  sessions[[key]]
}

stage_bundle <- function(f,paths) {
  key <- paste(paths,collapse="|")
  if (is.null(sessions[[key]])) {
    root <- tempfile("pleias-")
    dir.create(root,mode="0700")
    for (k in names(paths)) {
      dest <- file.path(root,basename(f$artifacts[[k]]$path))
      if (!suppressWarnings(file.link(paths[[k]],dest)) && !file.copy(paths[[k]],dest))
        stop("Cannot stage ",k)
    }
    sessions[[key]] <- root
  }
  sessions[[key]]
}

printed_page <- function(img,i,bundle,symbol,threshold) {
  if (!requireNamespace("png",quietly=TRUE)) stop("Install png for Pleias")
  input <- tempfile(fileext=".png")
  output <- tempfile(fileext=".json")
  on.exit(unlink(c(input,output)))
  png::writePNG(img,input)
  path <- function(x) c(charToRaw(enc2utf8(x)),as.raw(0))
  res <- .C(symbol,path(bundle),path(input),path(output),status=1L)
  if (res$status!=0L) stop("Pleias failed: ",paste(readLines(output,warn=FALSE),collapse=" "))
  z <- jsonlite::read_json(output,simplifyVector=FALSE)
  lines <- data.frame(text=character(),x0=numeric(),y0=numeric(),x1=numeric(),
                      y1=numeric(),confidence=numeric(),review=logical())
  if (length(z$Page$lines)) lines <- do.call(rbind,lapply(z$Page$lines,function(l)
    data.frame(text=l$text,as.data.frame(l$bbox),confidence=l$confidence,
               review=l$confidence<threshold)))
  tables <- lapply(Filter(function(e) e$type=="table" && length(e$cells)>0,z$Elements),
    function(e) do.call(rbind,lapply(e$cells,function(cell)
      data.frame(text=cell$text,row=cell$row+1L,column=cell$col+1L,
                 row_span=cell$row_span,column_span=cell$col_span,
                 header=cell$is_header,empty=cell$empty))))
  list(page=i,width=z$Page$width,height=z$Page$height,lines=lines,tables=tables,
       rotation=z$Rotation,markdown=z$Markdown,elements=z$Elements)
}
