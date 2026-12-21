// A test-only stand-in for onnxr: one float input, first output.
package main

/*
#include <stdlib.h>
*/
import "C"

import (
	"sync"
	"unsafe"

	onnx "github.com/CathalByrneGit/goonnx"
)

var (
	mu     sync.Mutex
	models = map[string]*onnx.Model{}
	last   []float32
	errMsg string
)

//export shim_run
func shim_run(path **C.char, x *C.double, dims *C.int, nd *C.int, outlen *C.int, outnd *C.int, outdims *C.int, ok *C.int) {
	mu.Lock()
	defer mu.Unlock()
	*ok = 0
	p := C.GoString(*path)
	m := models[p]
	if m == nil {
		var err error
		if m, err = onnx.LoadFile(p); err != nil {
			errMsg = err.Error()
			return
		}
		models[p] = m
	}
	n := int(*nd)
	ds := unsafe.Slice((*C.int)(dims), n)
	shape := make([]int, n)
	size := 1
	for i, d := range ds {
		shape[i] = int(d)
		size *= int(d)
	}
	t := onnx.NewFloat(shape...)
	xs := unsafe.Slice((*C.double)(x), size)
	for i := range xs {
		t.F[i] = float32(xs[i])
	}
	out, err := m.Run(map[string]*onnx.Tensor{m.Inputs[0].Name: t})
	if err != nil {
		errMsg = err.Error()
		return
	}
	o := out[m.Outputs[0].Name]
	last = append(last[:0], o.F...)
	*outlen = C.int(len(last))
	*outnd = C.int(len(o.Shape))
	od := unsafe.Slice((*C.int)(outdims), 8)
	for i, d := range o.Shape {
		od[i] = C.int(d)
	}
	*ok = 1
}

//export shim_get
func shim_get(out *C.double) {
	mu.Lock()
	defer mu.Unlock()
	os := unsafe.Slice((*C.double)(out), len(last))
	for i, v := range last {
		os[i] = C.double(v)
	}
}

func main() {}
