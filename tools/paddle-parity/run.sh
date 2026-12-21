#!/bin/sh
# Compare ocrformulas' paddle-page-v1 (R) with OCRKit's (Go) line by line.
#   tools/paddle-parity/run.sh <ocrkit checkout> <model> <image.png>...
# R's networks run through a test-only onnxr stand-in backed by goonnx, the
# engine OCRKit uses, so this checks the pipeline steps, not the engines.
# Needs Go and R. Downloads the model for both runtimes.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
pkg=$(cd "$here/../.." && pwd)
ocrkit=$(cd "${1:?usage: run.sh <ocrkit checkout> <model> <image>...}" && pwd)
model=${2:?model}
shift 2
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
gover=$(sed -n 's/^go //p' "$ocrkit/go.mod")
goonnx=$(grep 'CathalByrneGit/goonnx ' "$ocrkit/go.mod" | awk '{print $2}')

mkdir -p "$work/shim" "$work/golines" "$work/lib"
cp "$here/shim/main.go" "$work/shim/"
printf 'module onnxshim\n\ngo %s\n\nrequire github.com/CathalByrneGit/goonnx %s\n' "$gover" "$goonnx" > "$work/shim/go.mod"
grep CathalByrneGit/goonnx "$ocrkit/go.sum" > "$work/shim/go.sum"
(cd "$work/shim" && GOWORK=off GOFLAGS=-mod=mod go build -buildmode=c-shared -o "$work/libshim.so" .)

cp "$here/golines/main.go" "$work/golines/"
printf 'module golines\n\ngo %s\n\nrequire github.com/CathalByrneGit/ocrkit v0.0.0\nreplace github.com/CathalByrneGit/ocrkit => %s\n' "$gover" "$ocrkit" > "$work/golines/go.mod"
cp "$ocrkit/go.sum" "$work/golines/"
(cd "$work/golines" && GOWORK=off GOFLAGS=-mod=mod go build -o "$work/golines-bin" .)

R CMD INSTALL -l "$work/lib" "$here/onnxr" >/dev/null
R CMD INSTALL -l "$work/lib" "$pkg" >/dev/null
images=""
for i in "$@"; do images="$images $(cd "$(dirname "$i")" && pwd)/$(basename "$i")"; done
cd "$work"
# shellcheck disable=SC2086
LC_ALL=C.UTF-8 ONNXR_SHIM_LIB="$work/libshim.so" PARITY_LIB="$work/lib" Rscript "$here/r_lines.R" "$model" $images
# shellcheck disable=SC2086
./golines-bin "$model" $images
if cmp -s "r-$model.tsv" "go-$model.tsv"; then
  echo "$model: identical, $(($(wc -l < "go-$model.tsv") - 1)) lines"
else
  diff "r-$model.tsv" "go-$model.tsv"
  exit 1
fi
