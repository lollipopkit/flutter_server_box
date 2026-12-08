// Copyright (c) ServerBox Contributors
// SPDX-License-Identifier: AGPL-3.0-or-later

package main

/*
#cgo LDFLAGS: -framework CoreFoundation
#include <CoreFoundation/CoreFoundation.h>
#include <errno.h>
#include <stdlib.h>
#include <string.h>

static int sbm_exclude_from_backup(const char *path, int *out_errno) {
	CFURLRef url = CFURLCreateFromFileSystemRepresentation(
		kCFAllocatorDefault, (const UInt8 *)path, (CFIndex)strlen(path), true);
	if (url == NULL) {
		*out_errno = EINVAL;
		return 0;
	}
	CFErrorRef cfErr = NULL;
	Boolean ok = CFURLSetResourcePropertyForKey(
		url, kCFURLIsExcludedFromBackupKey, kCFBooleanTrue, &cfErr);
	CFRelease(url);
	if (!ok) {
		int code = EIO;
		if (cfErr != NULL) {
			CFStringRef domain = CFErrorGetDomain(cfErr);
			if (domain != NULL && CFEqual(domain, kCFErrorDomainPOSIX)) {
				code = (int)CFErrorGetCode(cfErr);
			}
			CFRelease(cfErr);
		}
		*out_errno = code;
		return 0;
	}
	return 1;
}
*/
import "C"

import (
	"fmt"
	"syscall"
	"unsafe"
)

// excludeFromBackup keeps the node key out of iCloud / Finder / Time Machine
// backups: a restored copy on another device would share this node identity.
// Volumes that do not support the backup attribute (ENOTSUP/EOPNOTSUPP) are not
// backed up to iCloud or Time Machine either and succeed without error.
func excludeFromBackup(dir string) error {
	cs := C.CString(dir)
	defer C.free(unsafe.Pointer(cs))
	var errno C.int
	if C.sbm_exclude_from_backup(cs, &errno) == 0 {
		err := syscall.Errno(errno)
		if err == syscall.ENOTSUP || err == syscall.EOPNOTSUPP {
			return nil
		}
		return fmt.Errorf("exclude %s from backup failed: %w", dir, err)
	}
	return nil
}
