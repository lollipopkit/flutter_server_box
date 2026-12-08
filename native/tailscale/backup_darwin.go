// Copyright (c) ServerBox Contributors
// SPDX-License-Identifier: AGPL-3.0-or-later

package main

/*
#cgo LDFLAGS: -framework CoreFoundation
#include <CoreFoundation/CoreFoundation.h>
#include <stdlib.h>
#include <string.h>

static int sbm_exclude_from_backup(const char *path) {
	CFURLRef url = CFURLCreateFromFileSystemRepresentation(
		kCFAllocatorDefault, (const UInt8 *)path, (CFIndex)strlen(path), true);
	if (url == NULL) {
		return 0;
	}
	Boolean ok = CFURLSetResourcePropertyForKey(
		url, kCFURLIsExcludedFromBackupKey, kCFBooleanTrue, NULL);
	CFRelease(url);
	return ok ? 1 : 0;
}
*/
import "C"

import (
	"fmt"
	"unsafe"
)

// excludeFromBackup keeps the node key out of iCloud / Finder / Time Machine
// backups: a restored copy on another device would share this node identity.
func excludeFromBackup(dir string) error {
	cs := C.CString(dir)
	defer C.free(unsafe.Pointer(cs))
	if C.sbm_exclude_from_backup(cs) == 0 {
		return fmt.Errorf("exclude %s from backup failed", dir)
	}
	return nil
}
