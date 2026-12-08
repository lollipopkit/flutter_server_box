// Copyright (c) ServerBox Contributors
// SPDX-License-Identifier: AGPL-3.0-or-later

//go:build !darwin

package main

// excludeFromBackup is a no-op: Android excludes the directory through
// backup_rules, and desktop platforms have no implicit app-data backup.
func excludeFromBackup(string) error { return nil }
