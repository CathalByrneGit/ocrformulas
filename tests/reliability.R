library(ocrformulas)
parts <- as.list(c("<pad>","<bos>","<eos>","<unk>","$","x","+","y"))
decode <- ocrformulas:::math_decode
stopifnot(identical(decode(4:7,parts),list(text="$x+y",incomplete=TRUE)),
          identical(decode(c(4:7,4),parts),list(text="$x+y$",incomplete=FALSE)))

words <- data.frame(x=c(0,20,40,120,0),y=c(10,11,10,10,24),width=18,
                    height=12,text=c("Total","net","due","100","Next"))
lines <- ocrformulas:::pdf_lines(words)
stopifnot(identical(lines$text,c("Total net due","100","Next")),
          lines$y1[1]==23, nrow(ocrformulas:::pdf_lines(words[1,]))==1)

rgba <- array(0,c(1,20,4))
rgb <- ocrformulas:::rgb_input(rgba)
stopifnot(identical(dim(rgb),c(1L,20L,3L)),all(rgb==1))

path <- tempfile(fileext=".txt")
writeLines(c("A","B"),path)
alphabet <- ocrformulas:::paddle_alphabet
stopifnot(identical(alphabet(path),c("","A","B"," ")))
unlink(path)
stopifnot(identical(alphabet(path),c("","A","B"," ")))

regions <- ocrformulas:::upright_regions
gray <- matrix(255,32,1200)
boxes <- list(c(0,0,1200,10),c(0,0,12,10),c(0,12,48,22))
result <- regions(boxes,gray,function(crop)
  list(text=if(ncol(crop)>100) "ok" else "",confidence=.9,review=FALSE))
stopifnot(identical(result$lines$text,"ok"),!"reason" %in% names(result$lines),
          identical(result$rejected$reason,c("crop_too_wide","empty_text")),
          all(result$rejected$review),result$rejected$x1[1]==1200)
blank <- regions(list(),gray,identity)
stopifnot(nrow(blank$lines)==0,nrow(blank$rejected)==0)
