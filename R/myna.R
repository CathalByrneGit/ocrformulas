myna_line <- function(input, f, preset, offline) {
  img <- rgb_input(input)
  if (nrow(img) != 32L || ncol(img) < 8L || ncol(img) > 4096L)
    stop("Supply a prepared 32-pixel high ink crop, width 8 to 4096.")
  if (any(img[,,1] != img[,,2]) || any(img[,,1] != img[,,3]))
    stop("Supply grayscale ink values with zero for background.")
  paths <- fetch(f, offline)
  key <- paste(paths, collapse = "|")
  if (is.null(sessions[[key]])) {
    v <- jsonlite::read_json(paths[["config"]])$vocab
    if (is.character(v)) v <- jsonlite::parse_json(v)
    sessions[[key]] <- list(net = onnxr::onnx_model(paths[["network"]]),
                            chars = unlist(v$chars), blank = if (is.null(v$blank)) 0L else v$blank)
  }
  m <- sessions[[key]]
  width <- ncol(img)
  x <- array(0, c(1L, 1L, 32L, 8L * ceiling(width / 8L)))
  x[1L, 1L, , seq_len(width)] <- img[,,1L]
  out <- onnxr::onnx_run(m$net, x=x, widths=array(width, 1L))
  decode_ids(out,m,f,preset)
}

decode_ids <- function(out,m,f,preset) {
  frames <- seq_len(min(out$lengths[1L], length(out$ids)))
  ids <- as.numeric(out$ids)[frames]
  keep <- which(ids != m$blank & !duplicated_adjacent(ids))
  chars <- rep("", length(keep))
  valid <- ids[keep] > 0 & ids[keep] <= length(m$chars)
  chars[valid] <- m$chars[ids[keep][valid]]
  text <- paste0(chars, collapse="")
  if (grepl("[^\\x20-\\x7E]", text, perl=TRUE))
    stop("This profile supports ASCII output only.")
  score <- if (length(keep)) mean(as.numeric(out$conf)[keep]) else 0
  list(text=text, confidence=score, review=score<f$presets[[preset]]$threshold,
       formula=f, preset=preset)
}

duplicated_adjacent <- function(ids) {
  if (!length(ids)) return(logical())
  c(FALSE, diff(ids) == 0)
}
