// Copyright (c) ServerBox Contributors
// SPDX-License-Identifier: AGPL-3.0-or-later

package main

/*
#include <stdint.h>
#include <stdlib.h>
*/
import "C"

import (
	"time"
	"unsafe"
)

func goStr(s *C.char) string {
	if s == nil {
		return ""
	}
	return C.GoString(s)
}

func recoverCode(ret *C.int32_t) {
	if recover() != nil {
		*ret = C.int32_t(CodeInternal)
	}
}

//export sbm_ts_open
func sbm_ts_open(
	accountID *C.char,
	stateDir *C.char,
	hostname *C.char,
	controlURL *C.char,
	authKey *C.char,
	ephemeral C.int32_t,
	outHandle *C.int32_t,
) (ret C.int32_t) {
	defer recoverCode(&ret)
	if outHandle == nil {
		return C.int32_t(CodeInvalidArg)
	}
	*outHandle = 0
	handle, code, _ := openNode(NodeConfig{
		AccountID:  goStr(accountID),
		StateDir:   goStr(stateDir),
		Hostname:   goStr(hostname),
		ControlURL: goStr(controlURL),
		AuthKey:    goStr(authKey),
		Ephemeral:  ephemeral != 0,
	})
	if code != CodeOK {
		return C.int32_t(code)
	}
	*outHandle = C.int32_t(handle)
	return C.int32_t(CodeOK)
}

//export sbm_ts_lookup
func sbm_ts_lookup(accountID *C.char) (ret C.int32_t) {
	defer func() {
		if recover() != nil {
			ret = 0
		}
	}()
	return C.int32_t(lookupNode(goStr(accountID)))
}

//export sbm_ts_start
func sbm_ts_start(handle C.int32_t) (ret C.int32_t) {
	defer recoverCode(&ret)
	n := getNode(int32(handle))
	if n == nil {
		return C.int32_t(CodeInvalidHandle)
	}
	return C.int32_t(n.start())
}

//export sbm_ts_start_login_interactive
func sbm_ts_start_login_interactive(handle C.int32_t) (ret C.int32_t) {
	defer recoverCode(&ret)
	n := getNode(int32(handle))
	if n == nil {
		return C.int32_t(CodeInvalidHandle)
	}
	return C.int32_t(n.startLoginInteractive())
}

//export sbm_ts_wait_up
func sbm_ts_wait_up(handle C.int32_t, timeoutMs C.int32_t) (ret C.int32_t) {
	defer recoverCode(&ret)
	n := getNode(int32(handle))
	if n == nil {
		return C.int32_t(CodeInvalidHandle)
	}
	return C.int32_t(n.waitUp(time.Duration(timeoutMs) * time.Millisecond))
}

//export sbm_ts_get_state_json
func sbm_ts_get_state_json(handle C.int32_t, outJSON **C.char) (ret C.int32_t) {
	defer recoverCode(&ret)
	if outJSON == nil {
		return C.int32_t(CodeInvalidArg)
	}
	*outJSON = nil
	n := getNode(int32(handle))
	if n == nil {
		return C.int32_t(CodeInvalidHandle)
	}
	raw, code := n.stateJSON()
	if code != CodeOK {
		return C.int32_t(code)
	}
	*outJSON = C.CString(raw)
	return C.int32_t(CodeOK)
}

//export sbm_ts_status_json
func sbm_ts_status_json(handle C.int32_t, timeoutMs C.int32_t, outJSON **C.char) (ret C.int32_t) {
	defer recoverCode(&ret)
	if outJSON == nil {
		return C.int32_t(CodeInvalidArg)
	}
	*outJSON = nil
	n := getNode(int32(handle))
	if n == nil {
		return C.int32_t(CodeInvalidHandle)
	}
	raw, code := n.statusJSON(time.Duration(timeoutMs) * time.Millisecond)
	if code != CodeOK {
		return C.int32_t(code)
	}
	*outJSON = C.CString(raw)
	return C.int32_t(CodeOK)
}

//export sbm_ts_dial_tcp
func sbm_ts_dial_tcp(
	handle C.int32_t,
	host *C.char,
	port C.int32_t,
	timeoutMs C.int32_t,
	outConnID *C.int32_t,
	outErr **C.char,
) (ret C.int32_t) {
	defer recoverCode(&ret)
	if outErr != nil {
		*outErr = nil
	}
	if outConnID == nil {
		return C.int32_t(CodeInvalidArg)
	}
	*outConnID = 0
	n := getNode(int32(handle))
	if n == nil {
		return C.int32_t(CodeInvalidHandle)
	}
	connID, code, errMsg := n.dialTCP(
		goStr(host),
		int32(port),
		time.Duration(timeoutMs)*time.Millisecond,
	)
	if code != CodeOK {
		if outErr != nil && errMsg != "" {
			*outErr = C.CString(errMsg)
		}
		return C.int32_t(code)
	}
	*outConnID = C.int32_t(connID)
	return C.int32_t(CodeOK)
}

//export sbm_ts_conn_read
func sbm_ts_conn_read(
	connID C.int32_t,
	buf unsafe.Pointer,
	bufLen C.int32_t,
	timeoutMs C.int32_t,
	outRead *C.int32_t,
) (ret C.int32_t) {
	defer recoverCode(&ret)
	if outRead == nil || (buf == nil && bufLen > 0) || bufLen < 0 {
		return C.int32_t(CodeInvalidArg)
	}
	*outRead = 0
	if bufLen == 0 {
		return C.int32_t(CodeOK)
	}
	slice := unsafe.Slice((*byte)(buf), int(bufLen))
	n, code := connRead(int32(connID), slice, time.Duration(timeoutMs)*time.Millisecond)
	*outRead = C.int32_t(n)
	return C.int32_t(code)
}

//export sbm_ts_conn_write
func sbm_ts_conn_write(
	connID C.int32_t,
	buf unsafe.Pointer,
	bufLen C.int32_t,
	timeoutMs C.int32_t,
	outWritten *C.int32_t,
) (ret C.int32_t) {
	defer recoverCode(&ret)
	if outWritten == nil || (buf == nil && bufLen > 0) || bufLen < 0 {
		return C.int32_t(CodeInvalidArg)
	}
	*outWritten = 0
	if bufLen == 0 {
		return C.int32_t(CodeOK)
	}
	slice := unsafe.Slice((*byte)(buf), int(bufLen))
	n, code := connWrite(int32(connID), slice, time.Duration(timeoutMs)*time.Millisecond)
	*outWritten = C.int32_t(n)
	return C.int32_t(code)
}

//export sbm_ts_conn_close_write
func sbm_ts_conn_close_write(connID C.int32_t) (ret C.int32_t) {
	defer recoverCode(&ret)
	return C.int32_t(connCloseWrite(int32(connID)))
}

//export sbm_ts_conn_close
func sbm_ts_conn_close(connID C.int32_t) (ret C.int32_t) {
	defer recoverCode(&ret)
	return C.int32_t(connClose(int32(connID)))
}

//export sbm_ts_logout
func sbm_ts_logout(handle C.int32_t, timeoutMs C.int32_t) (ret C.int32_t) {
	defer recoverCode(&ret)
	n := getNode(int32(handle))
	if n == nil {
		return C.int32_t(CodeInvalidHandle)
	}
	return C.int32_t(n.logout(time.Duration(timeoutMs) * time.Millisecond))
}

//export sbm_ts_close
func sbm_ts_close(handle C.int32_t) (ret C.int32_t) {
	defer recoverCode(&ret)
	return C.int32_t(closeNode(int32(handle)))
}

//export sbm_ts_set_account_deleted
func sbm_ts_set_account_deleted(accountID *C.char, deleted C.int32_t) (ret C.int32_t) {
	defer recoverCode(&ret)
	if accountID == nil {
		return C.int32_t(CodeInvalidArg)
	}
	setAccountDeleted(C.GoString(accountID), deleted != 0)
	return C.int32_t(CodeOK)
}

//export sbm_ts_last_error
func sbm_ts_last_error(handle C.int32_t, outMsg **C.char) (ret C.int32_t) {
	defer recoverCode(&ret)
	if outMsg == nil {
		return C.int32_t(CodeInvalidArg)
	}
	*outMsg = nil
	n := getNode(int32(handle))
	if n == nil {
		return C.int32_t(CodeInvalidHandle)
	}
	*outMsg = C.CString(n.lastError())
	return C.int32_t(CodeOK)
}

//export sbm_ts_free_string
func sbm_ts_free_string(ptr *C.char) {
	defer func() { _ = recover() }()
	if ptr != nil {
		C.free(unsafe.Pointer(ptr))
	}
}

//export sbm_tc_validate_addr
func sbm_tc_validate_addr(addr *C.char, outErr **C.char) (ret C.int32_t) {
	defer recoverCode(&ret)
	if outErr != nil {
		*outErr = nil
	}
	_, code, errMsg := validateTailcatAddr(goStr(addr))
	if code != CodeOK && outErr != nil && errMsg != "" {
		*outErr = C.CString(errMsg)
	}
	return C.int32_t(code)
}

//export sbm_tc_dial_tcp
func sbm_tc_dial_tcp(
	addr *C.char,
	derpMapURL *C.char,
	port C.int32_t,
	timeoutMs C.int32_t,
	outConnID *C.int32_t,
	outErr **C.char,
) (ret C.int32_t) {
	defer recoverCode(&ret)
	if outErr != nil {
		*outErr = nil
	}
	if outConnID == nil {
		return C.int32_t(CodeInvalidArg)
	}
	*outConnID = 0
	connID, code, errMsg := tailcatDialTCP(
		goStr(addr),
		goStr(derpMapURL),
		int32(port),
		time.Duration(timeoutMs)*time.Millisecond,
	)
	if code != CodeOK {
		if outErr != nil && errMsg != "" {
			*outErr = C.CString(errMsg)
		}
		return C.int32_t(code)
	}
	*outConnID = C.int32_t(connID)
	return C.int32_t(CodeOK)
}
