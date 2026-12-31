recipe_ops <- function(steps) {
  stopifnot(is.list(steps),is.null(names(steps)),length(steps) %in% 1:8)
  vapply(steps,function(p) {
    stopifnot(is.list(p),text1(p[["op"]]))
    p[["op"]]
  },character(1))
}

recipe_roles <- function(f) {
  switch(recipe_ops(f$steps)[1],
    "detect-db"=c("network","config","detector"),
    "encode-math1d"=c("math1d_v2_enc","math1d_v2_dec_step_kv",
                      "math1d_v2_vocab","math1d_v2_config"),
    "rel2-layout"=c("network","glyphs"),
    c("network","config"))
}

# Only built-in transitions are allowed. Validate nested line recipes before
# opening inputs or fetching any artifact.
compile_recipe <- function(f) {
  ops <- recipe_ops(f$steps)
  first <- f$steps[[1]]
  if (ops[1]=="detect-db") {
    stopifnot(identical(ops,c("detect-db","map-crops")))
    fields(first,c("op","max_side"))
    stopifnot(is.integer(first$max_side),length(first$max_side)==1,
              first$max_side>=32,first$max_side<=4096,
              endsWith(f$artifacts$detector$path,".onnx"))
    mapper <- f$steps[[2]]
    fields(mapper,c("op","steps"))
    child <- f
    child$steps <- mapper$steps
    recognize <- compile_line(child)
    return(function(input,preset,pages,width,height,offline,controls) {
      stopifnot(is.null(width),is.null(height))
      read_pages(input,f,preset,pages,offline,recognize,first$max_side,controls)
    })
  }
  if (ops[1]=="rel2-layout") {
    stopifnot(identical(ops,"rel2-layout") || identical(ops,c("rel2-layout","resolve-headers")),
              endsWith(f$artifacts$network$path,".onnx"),endsWith(f$artifacts$glyphs$path,".npy"))
    for (p in f$steps) fields(p,"op")
    return(function(input,preset,pages,width,height,offline,controls)
      read_layout(input,f,preset,pages,width,height,offline,length(ops)==2))
  }
  if (ops[1]=="encode-math1d") {
    stopifnot(identical(ops,c("encode-math1d","greedy-kv","decode-math1d")))
    fields(first,"op")
    fields(f$steps[[2]],c("op","max_tokens"))
    fields(f$steps[[3]],"op")
    limit <- f$steps[[2]]$max_tokens
    stopifnot(is.integer(limit),length(limit)==1,limit>=1,limit<=4096)
    for (role in recipe_roles(f))
      stopifnot(endsWith(f$artifacts[[role]]$path,if (grepl("config|vocab",role)) ".json" else ".onnx"))
    return(function(input,preset,pages,width,height,offline,controls) {
      stopifnot(is.null(pages),is.null(width),is.null(height))
      state <- math_encode(input,fetch(f,offline))
      math_result(math_generate(state,limit),f,preset)
    })
  }
  recognize <- compile_line(f)
  function(input,preset,pages,width,height,offline,controls) {
    stopifnot(is.null(pages),is.null(width),is.null(height))
    recognize(rgb_input(input),preset,fetch(f,offline))
  }
}
