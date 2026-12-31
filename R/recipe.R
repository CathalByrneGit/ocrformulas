# Constructors validate data before any model download or execution.
compile_recipe <- function(f) {
  stopifnot(is.list(f$steps),is.null(names(f$steps)),length(f$steps) %in% 1:8)
  bounded <- function(x) is.integer(x) && length(x)==1 && x>=1 && x<=4096
  scalar <- function(x) is.numeric(x) && length(x)==1 && is.finite(x)
  # Each constructor checks its parameters and returns a closed operation.
  model <- function(path) {
    if (is.null(sessions[[path]])) sessions[[path]] <- onnxr::onnx_model(path)
    sessions[[path]]
  }
  ops <- list(
    "pack-ink"=function(p) {
      fields(p,c("op","height","multiple"))
      stopifnot(bounded(p$height),bounded(p$multiple),p$multiple<=64)
      function(x,paths) {
        w <- ncol(x)
        stopifnot(nrow(x)==p$height,w>=8,w<=4096,
                  all(x[,,1]==x[,,2]),all(x[,,1]==x[,,3]))
        a <- array(0,c(1,1,p$height,p$multiple*ceiling(w/p$multiple)))
        a[1,1,,seq_len(w)] <- x[,,1]
        list(x=a,widths=array(w,1L))
      }
    },
    "onnx-widths"=function(p) {
      fields(p,c("op","model"))
      stopifnot(identical(p$model,"network"),endsWith(f$artifacts$network$path,".onnx"))
      function(x,paths) onnxr::onnx_run(model(paths[[p$model]]),x=x$x,widths=x$widths)
    },
    "decode-ids"=function(p) {
      fields(p,c("op","dictionary"))
      stopifnot(identical(p$dictionary,"config"),endsWith(f$artifacts$config$path,".json"))
      function(x,paths) {
        v <- jsonlite::read_json(paths[[p$dictionary]])$vocab
        if (is.character(v)) v <- jsonlite::parse_json(v)
        stopifnot(all(c("ids","lengths","conf") %in% names(x)),length(v$chars)>0)
        m <- list(chars=unlist(v$chars),blank=if(is.null(v$blank)) 0L else v$blank)
        decode_ids(x,m,f,"default")[c("text","confidence")]
      }
    },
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
      stopifnot(matches(p$channels,"^(rgb|bgr)\\z"),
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
      stopifnot(identical(p$model,"network"),
                endsWith(f$artifacts[[p$model]]$path,".onnx"))
      function(x,paths) {
        net <- model(paths[[p$model]])
        onnxr::onnx_run(net,x,simplify=TRUE)
      }
    },
    "ctc-greedy"=function(p) {
      fields(p,c("op","dictionary","append_space"))
      stopifnot(identical(p$dictionary,"config"),
                tools::file_ext(f$artifacts[[p$dictionary]]$path) %in% c("txt","yml"),
                is.logical(p$append_space),length(p$append_space)==1,!is.na(p$append_space))
      function(x,paths) {
        chars <- c("",paddle_chars(paths[[p$dictionary]]),if(p$append_space) " ")
        stopifnot(length(dim(x))==3,dim(x)[1]==1,dim(x)[3]==length(chars))
        prob <- matrix(x,ncol=length(chars))
        ids <- max.col(prob,"first")
        keep <- which(ids!=1 & c(TRUE,diff(ids)!=0))
        score <- if(length(keep)) mean(prob[cbind(keep,ids[keep])]) else 0
        list(text=paste0(chars[ids[keep]],collapse=""),confidence=score)
      }
    })
  types <- list("resize-nearest"=c("rgb","rgb"),"pack-nchw"=c("rgb","tensor"),
                "pack-ink"=c("rgb","widths"),"onnx-widths"=c("widths","ids"),
                "onnx-single"=c("tensor","prob"),"ctc-greedy"=c("prob","line"),
                "decode-ids"=c("ids","line"))
  type <- "rgb"
  steps <- list()
  for (p in f$steps) {
    op <- p[["op"]]
    if (!text1(op) || !op %in% names(ops)) stop("Unknown recipe operation")
    if (type!=types[[op]][1]) stop("Incompatible input for ",op)
    steps[[length(steps)+1L]] <- ops[[op]](p)
    type <- types[[op]][2]
  }
  if (type!="line") stop("Recipe must produce a line")
  function(image,preset,offline) {
    x <- rgb_input(image)
    paths <- fetch(f,offline)
    for (step in steps) x <- step(x,paths)
    x$review <- x$confidence<f$presets[[preset]]$threshold
    x$formula <- f
    x$preset <- preset
    x
  }
}
