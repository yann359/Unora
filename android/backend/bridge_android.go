package main

/*
#include <stdlib.h>
*/
import "C"
import "context"

//export unoraCall
func unoraCall(id C.longlong, data *C.char, n C.int) *C.char {
	return C.CString(dispatch(int64(id), C.GoStringN(data, n)))
}

//export unoraCancel
func unoraCancel(id C.longlong) {
	if value, ok := active.Load(int64(id)); ok {
		value.(context.CancelFunc)()
	}
}
