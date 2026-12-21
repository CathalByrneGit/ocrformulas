package main

import (
	"fmt"
	"image"
	_ "image/png"
	"os"
	"path/filepath"
	"strings"

	"github.com/CathalByrneGit/ocrkit/models"
)

func main() {
	model := os.Args[1]
	store := &models.Store{} // OCRKIT_MODELS or the user cache
	eng, err := store.Engine(models.Spec{Model: model})
	if err != nil {
		panic(err)
	}
	out, _ := os.Create("go-" + model + ".tsv")
	defer out.Close()
	fmt.Fprintln(out, "file\tx0\ty0\tx1\ty1\tconf\ttext")
	for _, p := range os.Args[2:] {
		f, _ := os.Open(p)
		img, _, err := image.Decode(f)
		f.Close()
		if err != nil {
			panic(err)
		}
		ls, err := eng.PageLines(img)
		if err != nil {
			panic(err)
		}
		for _, l := range ls {
			fmt.Fprintf(out, "%s\t%d\t%d\t%d\t%d\t%.17g\t%s\n", filepath.Base(p), l.X0, l.Y0, l.X1, l.Y1, l.Confidence, strings.TrimSpace(l.Text))
		}
	}
}
