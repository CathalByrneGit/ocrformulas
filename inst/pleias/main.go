// Package main provides an in-process C ABI for the R reader.
package main

import "C"
import (
	"encoding/json"
	"fmt"
	"image/png"
	"os"
	"sync"

	"github.com/CathalByrneGit/ocrkit/layout/pleias"
)

var mu sync.Mutex
var loaded string
var engine *pleias.Engine

func predict(dir, input string) (*pleias.PageResult, error) {
	mu.Lock()
	defer mu.Unlock()
	if engine == nil || loaded != dir {
		bundle, err := pleias.OpenBundle(dir)
		if err != nil {
			return nil, err
		}
		next, err := pleias.NewEngine(bundle)
		if err != nil {
			return nil, err
		}
		engine, loaded = next, dir
	}
	f, err := os.Open(input)
	if err != nil {
		return nil, err
	}
	defer f.Close()
	img, err := png.Decode(f)
	if err != nil {
		return nil, err
	}
	return engine.Read(img)
}

//export OCRFormulasRead
func OCRFormulasRead(dir, input, output *C.char, status *C.int) {
	*status = 1
	dest := C.GoString(output)
	fail := func(err any) { _ = os.WriteFile(dest, []byte(fmt.Sprint(err)), 0600) }
	defer func() {
		if err := recover(); err != nil {
			fail(err)
		}
	}()
	result, err := predict(C.GoString(dir), C.GoString(input))
	if err != nil {
		fail(err)
		return
	}
	data, err := json.Marshal(result)
	if err != nil {
		fail(err)
		return
	}
	if err = os.WriteFile(dest, data, 0600); err != nil {
		return
	}
	*status = 0
}
func main() {}
