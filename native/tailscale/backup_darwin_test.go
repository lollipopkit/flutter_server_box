// Copyright (c) ServerBox Contributors
// SPDX-License-Identifier: AGPL-3.0-or-later

package main

import (
	"testing"

	"golang.org/x/sys/unix"
)

func TestExcludeFromBackupMarksDir(t *testing.T) {
	dir := t.TempDir()
	if err := excludeFromBackup(dir); err != nil {
		t.Fatal(err)
	}
	buf := make([]byte, 256)
	if _, err := unix.Getxattr(dir, "com.apple.metadata:com_apple_backup_excludeItem", buf); err != nil {
		t.Fatalf("backup exclusion attribute missing: %v", err)
	}
}
