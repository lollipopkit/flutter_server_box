// Copyright (c) ServerBox Contributors
// SPDX-License-Identifier: AGPL-3.0-or-later

//go:build ts_omit_identityfederation

package main

// ambientAuthEnvVars lists the process environment variables that tsnet reads
// as fallback credentials when Server.AuthKey is empty in builds compiled with
// ts_omit_identityfederation (so TS_CLIENT_ID / TS_ID_TOKEN / TS_AUDIENCE are
// ignored by tsnet and must not block interactive login).
var ambientAuthEnvVars = []string{
	"TS_AUTHKEY",
	"TS_AUTH_KEY",
	"TS_CLIENT_SECRET",
}
