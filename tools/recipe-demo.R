# Experimental only. Run from the package root with the sibling catalogue.
library(ocrformulas)
root <- "../ocr-formulas"

compile_recipe <- function(recipe) {
  fields <- ocrformulas:::fields
  fields(recipe,c("schema","formula","steps"))
  stopifnot(identical(recipe$schema,1L),
            ocrformulas:::matches(recipe$formula,"^[a-z][a-z0-9-]*\\z"),
            is.list(recipe$steps),is.null(names(recipe$steps)),length(recipe$steps)==4)
  f <- ocr_info(file.path(root,"formulas",paste0(recipe$formula,".json")))
  stopifnot(identical(f$id,recipe$formula))
  bounded <- function(x) is.integer(x) && length(x)==1 && x>=1 && x<=4096
  scalar <- function(x) is.numeric(x) && length(x)==1 && is.finite(x)
  # Each constructor checks its parameters and returns a closed operation.
  ops <- list(
    "resize-nearest"=function(p) {
      fields(p,c("op","height","max_width"))
      stopifnot(bounded(p$height),bounded(p$max_width))
      function(x,paths) {
        w <- ceiling(ncol(x)*p$height/nrow(x))
        stopifnot(w>=1,w<=p$max_width)
        idx <- function(n,k) floor((seq_len(k)-.5)*n/k)+1
        x[idx(nrow(x),p$height),idx(ncol(x),w),,drop=FALSE]
      }
    },
    "pack-nchw"=function(p) {
      fields(p,c("op","channels","scale","offset","min_width"))
      stopifnot(ocrformulas:::matches(p$channels,"^(rgb|bgr)\\z"),
                bounded(p$min_width),scalar(p$scale),scalar(p$offset))
      function(x,paths) {
        channels <- if (p$channels=="bgr") 3:1 else 1:3
        y <- array(0,c(1,3,nrow(x),max(p$min_width,ncol(x))))
        y[1,,,seq_len(ncol(x))] <- aperm(x[,,channels,drop=FALSE]*p$scale+p$offset,c(3,1,2))
        y
      }
    },
    "onnx-single"=function(p) {
      fields(p,c("op","model"))
      stopifnot(ocrformulas:::text1(p$model),p$model %in% names(f$artifacts),
                endsWith(f$artifacts[[p$model]]$path,".onnx"))
      function(x,paths) {
        net <- onnxr::onnx_model(paths[[p$model]])
        onnxr::onnx_run(net,x,simplify=TRUE)
      }
    },
    "ctc-greedy"=function(p) {
      fields(p,c("op","dictionary","append_space"))
      stopifnot(ocrformulas:::text1(p$dictionary),p$dictionary %in% names(f$artifacts),
                tools::file_ext(f$artifacts[[p$dictionary]]$path) %in% c("txt","yml"),
                is.logical(p$append_space),length(p$append_space)==1,!is.na(p$append_space))
      function(x,paths) {
        chars <- c("",ocrformulas:::paddle_chars(paths[[p$dictionary]]),if(p$append_space) " ")
        stopifnot(length(dim(x))==3,dim(x)[1]==1,dim(x)[3]==length(chars))
        prob <- matrix(x,ncol=length(chars))
        ids <- max.col(prob,"first")
        keep <- which(ids!=1 & c(TRUE,diff(ids)!=0))
        score <- if(length(keep)) mean(prob[cbind(keep,ids[keep])]) else 0
        list(text=paste0(chars[ids[keep]],collapse=""),confidence=score)
      }
    })
  # First prototype permits exactly one compatible sequence of types.
  stopifnot(identical(vapply(recipe$steps,function(p) p[["op"]],character(1)),names(ops)))
  steps <- Map(function(build,p) build(p),ops,recipe$steps)
  function(image,preset="default") {
    stopifnot(ocrformulas:::text1(preset),preset %in% names(f$presets))
    paths <- ocrformulas:::fetch(f,TRUE)
    x <- ocrformulas:::rgb_input(image)
    for (step in steps) x <- step(x,paths)
    x$review <- x$confidence<f$presets[[preset]]$threshold
    x
  }
}

recipe <- jsonlite::read_json(file.path(root,"recipes/english-line.json"))
bad <- recipe
bad$steps[[2]]$extra <- TRUE
stopifnot(inherits(try(compile_recipe(bad),silent=TRUE),"try-error"))
bad <- recipe
bad$steps[[1]]$op <- "unknown"
stopifnot(inherits(try(compile_recipe(bad),silent=TRUE),"try-error"))
image <- file.path(root,"fixtures/line.png")
result <- compile_recipe(recipe)(image)
reference <- ocr_read(image,recipe$formula,offline=TRUE)
stopifnot(identical(result$text,"Invoice 12345"),
          isTRUE(all.equal(result,reference[names(result)],tolerance=1e-6)))
print(result)
