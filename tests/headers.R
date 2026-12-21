library(ocrformulas)
resolve <- ocrformulas:::resolve_headers
x <- data.frame(row=c(1L,1L,1L,1L,2L),column=c(1,2,2,3,1),
                cell=1:5,header=c(rep(TRUE,4),FALSE),
                x0=c(0,30,20,40,0),y0=c(6,0,12,12,24))
x$x1 <- x$x0+8
x$y1 <- x$y0+10
y <- resolve(x)
stopifnot(all(y$row==c(1,1,2,2,3)),all(y$row_span==c(2,1,1,1,1)),
          all(y$column_span==c(1,2,1,1,1)))
# Wrapped labels, shared cells and overlapping baselines must stay intact.
for (z in list(transform(x,x0=c(0,20,20,40,0),x1=c(8,28,28,48,8)),
               transform(x,cell=c(1,2,2,3,4)),transform(x,y1=y1+5))) {
  stopifnot(identical(resolve(z)$row,x$row))
}
