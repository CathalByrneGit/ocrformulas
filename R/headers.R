# A parent label centred between two child columns may be assigned to
# the first child's column and row. Require independent cell and box evidence.
resolve_headers <- function(tab) {
  tab$row_span <- 1L
  tab$column_span <- 1L
  h <- which(tab$row == 1L)
  if (!all(tab$header[h]) || anyDuplicated(tab$cell[h])) return(tab)
  by_col <- split(h,tab$column[h])
  counts <- lengths(by_col)
  if (any(counts > 2L) || !any(counts == 2L)) return(tab)
  pairs <- by_col[counts == 2L]
  top <- vapply(pairs,function(i) i[which.min(tab$y0[i])],integer(1))
  bottom <- setdiff(h,top)
  cx <- (tab$x0+tab$x1)/2
  cy <- (tab$y0+tab$y1)/2
  # Only recognise adjacent pairs with a common, distinct lower baseline.
  used <- integer()
  for (i in top) {
    cols <- tab$column[i]+0:1
    j <- bottom[match(cols,tab$column[bottom])]
    if (anyNA(j) || any(j %in% used)) return(tab)
    gap <- diff(cx[j])
    if (gap<=0 || abs(cx[i]-mean(cx[j]))>gap*0.2 ||
        tab$y1[i]>min(tab$y0[j]) ||
        abs(diff(cy[j]))>min(tab$y1[j]-tab$y0[j])/2) return(tab)
    used <- c(used,j)
  }
  if (max(tab$y1[top])>min(tab$y0[used])) return(tab)
  standalone <- setdiff(bottom,used)
  if (any(cy[standalone]<max(cy[top]) | cy[standalone]>min(cy[used]))) return(tab)
  tab$row[tab$row>1L] <- tab$row[tab$row>1L]+1L
  tab$row[used] <- 2L
  tab$column_span[top] <- 2L
  tab$row_span[standalone] <- 2L
  tab
}
