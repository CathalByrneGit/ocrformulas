# Greedy Math1D v2 inference for a single prepared line.
math_vocab <- function(v) {
  parts <- as.list(v$base_itos)
  for (i in seq_len(nrow(v$merges))) {
    m <- v$merges[i,]+1L
    stopifnot(m[3]==length(parts)+1L)
    parts[[m[3]]] <- c(parts[[m[1]]],parts[[m[2]]])
  }
  parts
}

math_decode <- function(ids,parts) {
  toks <- unlist(parts[ids[ids>3L]+1L],use.names=FALSE)
  close <- c("}1",")1","]1","\\right)1","\\right]1","\\right}1","\\right|1")
  out <- seg <- character()
  math <- intext <- FALSE
  for (t in toks) {
    if (t=="\\cont") next
    if (t %in% close) t <- sub("1$","",t)
    if (t %in% c("$","$$")) {
      out <- c(out,seg,t)
      seg <- character()
      math <- !math
      intext <- FALSE
      next
    }
    prior <- if (math) seg else out
    if (!intext && length(prior) && grepl("^\\\\[a-zA-Z]+$",prior[length(prior)]) &&
        grepl("^[a-zA-Z]",t)) prior <- c(prior," ")
    if (math && t=="\\text{") intext <- TRUE
    if (t=="}") intext <- FALSE
    prior <- c(prior,if (t=="\u2423") " " else t)
    if (math) seg <- prior else out <- prior
  }
  list(text=paste(c(out,seg),collapse=""), incomplete=math)
}

math_text <- function(ids,parts) math_decode(ids,parts)$text

math_line <- function(input,f,preset,offline,paths=fetch(f,offline)) {
  state <- math_encode(input,paths)
  math_result(math_generate(state,4096L),f,preset)
}

math_encode <- function(input,paths) {
  img <- rgb_input(input)
  if (nrow(img)!=96 || ncol(img)>2048 || ncol(img)<16)
    stop("Supply a 96-pixel high Math1D crop, width 16 to 2048 pixels")
  key <- paths[["math1d_v2_enc"]]
  session_key <- paste(paths, collapse = "|")
  if (is.null(sessions[[session_key]])) {
    v <- jsonlite::read_json(paths[["math1d_v2_vocab"]],simplifyVector=TRUE)
    sessions[[session_key]] <- list(enc=onnxr::onnx_model(key),
      dec=onnxr::onnx_model(paths[["math1d_v2_dec_step_kv"]]),
      cfg=jsonlite::read_json(paths[["math1d_v2_config"]]),
      parts=math_vocab(v),cont=which(v$itos=="\\cont"))
  }
  m <- sessions[[session_key]]
  w <- ncol(img)
  x <- array(0,c(1,1,96,8*ceiling(w/8)))
  x[1,1,,seq_len(w)] <- 1-round(255*(.299*img[,,1]+.587*img[,,2]+.114*img[,,3]))/255
  mem <- onnxr::onnx_run(m$enc,x,array(w,1))
  list(m=m,mem=mem)
}

math_generate <- function(state,limit) {
  m <- state$m
  mem <- state$mem
  cfg <- m$cfg
  stopifnot(is.numeric(cfg$max_len),length(cfg$max_len)==1,cfg$max_len>=1)
  sk <- sv <- array(0,c(cfg$dec_layers,1,cfg$heads,0,cfg$d/cfg$heads))
  token <- 1L
  ids <- scores <- numeric()
  for (step in seq_len(min(limit,cfg$max_len))-1L) {
    z <- onnxr::onnx_run(m$dec,array(token,1),array(step,1),sk,sv,mem$ck,mem$cv,mem$cmask)
    sk <- z$nsk
    sv <- z$nsv
    logits <- z$logits
    if (step==0L) logits[m$cont] <- -Inf
    token <- which.max(logits)-1L
    if (token==2L) break
    ids <- c(ids,token)
    scores <- c(scores,1/sum(exp(logits-max(logits))))
  }
  score <- if (length(ids)) mean(scores) else 0
  list(ids=ids,score=score,parts=m$parts,finished=token==2L)
}

math_result <- function(result,f,preset) {
  ids <- result$ids
  score <- result$score
  decoded <- math_decode(ids,result$parts)
  list(text=decoded$text,confidence=score,tokens=ids,
       review=score<f$presets[[preset]]$threshold || !result$finished || decoded$incomplete,formula=f,preset=preset)
}
