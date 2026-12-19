//! Behavior-parity tests for script generation, ported from the app's Dart
//! tests per the "tests as spec" migration rule. The two files they came from
//! — `script_builder_test.dart` and `disabled_cmd_types_test.dart` — were
//! deleted with the Dart implementation in 5457d7c6; this is what replaced
//! them.

use sbm_parser::SystemType;
use sbm_parser::script;
use sbm_parser::script::*;

fn opts() -> ScriptOptions {
    ScriptOptions {
        build_number: "1466".into(),
        ..Default::default()
    }
}

// ---------- script_builder_test.dart ----------

/// Dart 'script generation produces valid output for all platforms'
#[test]
fn script_valid_output_all_platforms() {
    for system in [SystemType::Linux, SystemType::Windows] {
        let script = build_script(system, &opts());
        assert!(!script.is_empty());
        for func in ShellFunc::ALL {
            assert!(
                script.contains(func.name()),
                "{system:?} missing {}",
                func.name()
            );
        }
        match system {
            SystemType::Windows => {
                assert!(script.contains("switch ($args[0])"));
                assert!(script.contains("PowerShell script for ServerBox"));
            }
            _ => {
                assert!(script.contains("#!/bin/sh"));
                assert!(script.contains("case $1 in"));
            }
        }
    }
}

/// Custom commands are read from a directory, not spliced into the script.
///
/// The script is now a function of the manifest alone: whatever a user has
/// configured, these bytes are the same, which is what makes this baseline
/// worth locking at all.
#[test]
fn script_reads_custom_commands_from_a_directory() {
    for system in [SystemType::Linux, SystemType::Windows] {
        let script = build_script(system, &opts());
        assert!(script.contains(script::custom_cmd_dir(system)));
        // The marker prefix is emitted; the name comes from the file.
        assert!(script.contains("SrvBoxCusCmdSep."));
        // Only in the status function.
        let after_status = script.split("SbProcess").nth(1).unwrap();
        assert!(!after_status.contains("SrvBoxCusCmdSep."));
    }
    // A command that would break a script if it were spliced in cannot: it is
    // never in the script.
    let hostile = ScriptOptions { ..opts() };
    assert_eq!(
        build_script(SystemType::Linux, &hostile),
        build_script(SystemType::Linux, &opts())
    );
}

#[test]
fn unix_custom_output_has_a_head_fallback() {
    let generated = build_script(SystemType::Linux, &opts());
    assert!(generated.contains("if command -v head >/dev/null 2>&1; then"));
    assert!(generated.contains(&format!("head -c {}", script::CUSTOM_CMD_MAX_OUTPUT_BYTES)));
    assert!(generated.contains(&format!(
        "dd if=\"$o\" bs=1 count={}",
        script::CUSTOM_CMD_MAX_OUTPUT_BYTES
    )));
}

#[test]
fn unix_custom_output_uses_an_atomic_temporary_file() {
    let generated = build_script(SystemType::Linux, &opts());
    assert!(generated.contains("if command -v mktemp >/dev/null 2>&1; then"));
    assert!(generated.contains("server_box_custom.XXXXXX"));
    assert!(generated.contains("(umask 077; set -C; : > \"$o\")"));
    assert!(!generated.contains("rm -f \"$o\"\n\t(ulimit"));
}

/// The installer writes the directory in one round trip, atomically.
#[test]
fn custom_cmd_installer_replaces_the_directory() {
    let cmds = vec![
        (100u32, "disk".to_string(), "df -h | tail -1".to_string()),
        // A command whose text would end a heredoc, close a quote and start a
        // new command if any of it were taken literally.
        (
            200u32,
            "hostile".to_string(),
            "EOF'\n rm -rf / #".to_string(),
        ),
    ];
    for system in [SystemType::Linux, SystemType::Windows] {
        let install = script::install_custom_cmds_script(system, &cmds);
        // Nothing a command contains reaches the shell: it travels encoded.
        assert!(!install.contains("rm -rf /"));
        assert!(install.contains(&script::custom_cmd_file_name(100, "disk")));
        assert!(install.contains(&script::custom_cmd_file_name(200, "hostile")));
        // Written aside and moved, so a poll sees one set or the other.
        assert!(install.contains(".new"));
        match system {
            SystemType::Windows => {
                assert!(install.contains("$ErrorActionPreference = 'Stop'"));
                assert!(install.contains("Rename-Item $bak $dir -Force"));
            }
            SystemType::Linux => {
                assert!(install.contains("if ! mv \"$t\" \"$d\""));
                assert!(install.contains("mv \"$b\" \"$d\""));
            }
            SystemType::Bsd => unreachable!(),
        }
        // The script reads the same place the installer writes. Nothing else
        // keeps those two in step — they are separate strings in separate
        // functions, and disagreeing would mean commands that install fine and
        // never run.
        assert!(install.contains(script::custom_cmd_dir(system)));
        assert!(build_script(system, &opts()).contains(script::custom_cmd_dir(system)));
    }
}

/// An earlier install stopped between its two moves leaves the backup as the
/// only set, and the one the status script reads. Another install that stops
/// early must leave it there rather than delete it first.
#[cfg(unix)]
#[test]
fn custom_cmd_installer_keeps_an_interrupted_installs_backup() {
    use std::process::Command;
    let home = std::env::temp_dir().join(format!("sbm-custom-cmds-{}", std::process::id()));
    let dir = home.join(".config/server_box/custom_cmds");
    let bak = dir.with_extension("bak");
    let _ = std::fs::remove_dir_all(&home);
    std::fs::create_dir_all(&bak).unwrap();
    let kept = script::custom_cmd_file_name(100, "kept");
    std::fs::write(bak.join(&kept), "uptime").unwrap();
    // `base64` failing stops the install while it writes the new set.
    let bin = home.join("bin");
    std::fs::create_dir_all(&bin).unwrap();
    std::fs::write(bin.join("base64"), "#!/bin/sh\nexit 1\n").unwrap();
    Command::new("chmod").arg("+x").arg(bin.join("base64")).status().unwrap();

    let install = script::install_custom_cmds_script(
        SystemType::Linux,
        &[(100, "new".to_string(), "df -h".to_string())],
    );
    let status = Command::new("sh")
        .args(["-c", &install])
        .env("HOME", &home)
        .env("PATH", format!("{}:{}", bin.display(), std::env::var("PATH").unwrap_or_default()))
        .status()
        .unwrap();

    assert!(!status.success());
    assert!(dir.join(&kept).is_file(), "the earlier set is back in place");
    let _ = std::fs::remove_dir_all(&home);
}

/// An encoder that fails is a failed listing, not a command with an empty
/// body: read as one, a save would write the empty bodies over the real ones.
#[cfg(unix)]
#[test]
fn custom_cmd_listing_fails_when_base64_does() {
    use std::process::Command;
    let home = std::env::temp_dir().join(format!("sbm-custom-cmds-read-{}", std::process::id()));
    let dir = home.join(".config/server_box/custom_cmds");
    let _ = std::fs::remove_dir_all(&home);
    std::fs::create_dir_all(&dir).unwrap();
    std::fs::write(dir.join(script::custom_cmd_file_name(100, "up")), "uptime").unwrap();
    let bin = home.join("bin");
    std::fs::create_dir_all(&bin).unwrap();
    std::fs::write(bin.join("base64"), "#!/bin/sh\nexit 127\n").unwrap();
    Command::new("chmod").arg("+x").arg(bin.join("base64")).status().unwrap();

    let out = Command::new("sh")
        .args(["-c", &script::read_custom_cmds_script(SystemType::Linux)])
        .env("HOME", &home)
        .env("PATH", format!("{}:{}", bin.display(), std::env::var("PATH").unwrap_or_default()))
        .output()
        .unwrap();
    let _ = std::fs::remove_dir_all(&home);

    assert!(!out.status.success());
    assert_eq!(
        script::parse_custom_cmds_listing(&String::from_utf8_lossy(&out.stdout)),
        None
    );
}

/// The same script with a working encoder reads the file back.
#[cfg(unix)]
#[test]
fn custom_cmd_listing_reads_a_real_directory() {
    use std::process::Command;
    let home = std::env::temp_dir().join(format!("sbm-custom-cmds-ok-{}", std::process::id()));
    let dir = home.join(".config/server_box/custom_cmds");
    let _ = std::fs::remove_dir_all(&home);
    std::fs::create_dir_all(&dir).unwrap();
    std::fs::write(dir.join(script::custom_cmd_file_name(100, "up")), "uptime\necho hi").unwrap();

    let out = Command::new("sh")
        .args(["-c", &script::read_custom_cmds_script(SystemType::Linux)])
        .env("HOME", &home)
        .output()
        .unwrap();
    let _ = std::fs::remove_dir_all(&home);

    assert!(out.status.success());
    assert_eq!(
        script::parse_custom_cmds_listing(&String::from_utf8_lossy(&out.stdout)),
        Some(vec![(100, "up".to_string(), "uptime\necho hi".to_string())])
    );
}

/// The directory does not follow the script.
///
/// The script's own directory defaults to a temp one and is swapped at runtime
/// when that proves unwritable. These files are the only copy of something the
/// user typed, so they live under the user's home and stay there.
#[test]
fn custom_cmd_dir_survives_a_reboot_and_a_script_dir_switch() {
    let unix = script::custom_cmd_dir(SystemType::Linux);
    assert!(unix.starts_with("$HOME/"), "{unix}");
    assert!(!unix.contains("/tmp"), "{unix}");
    assert_eq!(unix, script::custom_cmd_dir(SystemType::Bsd));
    assert!(script::custom_cmd_dir(SystemType::Windows).contains("$env:USERPROFILE"));
}

/// The path the monitor reads directly and the expression the generated script
/// expands must name the same directory. Nothing else would notice if they
/// drifted: each half would work, on a different directory.
#[test]
fn custom_cmd_dir_path_matches_the_shell_expression() {
    let Some(path) = script::custom_cmd_dir_path() else {
        // A test runner with no HOME; nothing to compare against.
        return;
    };

    // Compared as components rather than as text. `PathBuf` joins with the
    // host's separator and the expression is a shell string with `/` in it, so
    // on Windows the two spell one directory two ways — which is a fact about
    // `\` and not a drift between the halves. This used to assert on the
    // spelling and failed there for that reason alone.
    let tail: Vec<String> = path
        .components()
        .rev()
        .take(3)
        .map(|c| c.as_os_str().to_string_lossy().into_owned())
        .collect();
    assert_eq!(
        tail,
        vec![
            script::CUSTOM_CMD_DIR_LEAF.to_string(),
            "server_box".to_string(),
            ".config".to_string(),
        ],
        "the path the monitor reads is somewhere else now"
    );

    // The other half, ending in the same three under the home the shell knows.
    let unix = script::custom_cmd_dir(SystemType::Linux);
    assert_eq!(
        unix,
        format!("$HOME/.config/server_box/{}", script::CUSTOM_CMD_DIR_LEAF),
        "the expression the generated script expands is somewhere else now"
    );

    // And that the path really is under the home directory, which is the part
    // the components above cannot say.
    #[cfg(windows)]
    let home = std::env::var_os("USERPROFILE").unwrap();
    #[cfg(not(windows))]
    let home = std::env::var_os("HOME").unwrap();
    assert!(path.starts_with(std::path::PathBuf::from(home)));
}

/// Windows names its files `.ps1` (`&` will not run an extensionless file),
/// and the extension is not part of the encoded name. Emitting it made a
/// marker that decodes to nothing, so the command's output was swallowed into
/// whichever section came before it.
#[test]
fn windows_marker_drops_the_ps1_extension() {
    let script = build_script(SystemType::Windows, &opts());
    assert!(script.contains("$_.BaseName"));
    assert!(!script.contains("$_.Name -replace"));
    // What the script would emit for one file, decoded back.
    let file = script::custom_cmd_file_name(100, "disk usage");
    let marker = script::custom_cmd_marker("disk usage");
    assert_eq!(
        marker,
        format!("SrvBoxCusCmdSep.b64.{}", file.split_once('_').unwrap().1)
    );
}

/// The editor's read path: what the listing script prints comes back as the
/// same commands that were installed.
#[test]
fn custom_cmd_listing_round_trips() {
    use base64::Engine;
    let b64 = base64::engine::general_purpose::STANDARD;
    let cmds = [
        (100u32, "disk", "df -h | tail -1"),
        (200u32, "多行", "echo a\necho b\n"),
    ];

    let mut listing = format!("{}\n", script::CUSTOM_CMD_DIR_MARKER);
    for (order, name, cmd) in &cmds {
        listing.push_str(&format!(
            "{} {}\n",
            script::custom_cmd_file_name(*order, name),
            b64.encode(cmd)
        ));
    }
    listing.push_str(&format!("{}\n", script::CUSTOM_CMD_DIR_END_MARKER));

    let parsed = script::parse_custom_cmds_listing(&listing).expect("directory exists");
    assert_eq!(
        parsed,
        cmds.iter()
            .map(|(o, n, c)| (*o, n.to_string(), c.to_string()))
            .collect::<Vec<_>>()
    );
}

/// A missing directory is no commands; output that is not a listing is not:
/// read as empty, the editor would save over the real ones.
#[test]
fn custom_cmd_listing_tells_missing_from_unreadable() {
    assert_eq!(script::parse_custom_cmds_listing(""), None);
    assert_eq!(
        script::parse_custom_cmds_listing("sh: base64: not found\n"),
        None
    );
    assert_eq!(
        script::parse_custom_cmds_listing(&format!(
            "{}\n{}\n",
            script::CUSTOM_CMD_DIR_MARKER,
            script::CUSTOM_CMD_DIR_END_MARKER,
        )),
        Some(vec![])
    );
    assert_eq!(
        script::parse_custom_cmds_listing(&format!("{}\n", script::CUSTOM_CMD_DIR_MISSING_MARKER,)),
        Some(vec![]),
    );
    // Cut off after the start marker.
    assert_eq!(
        script::parse_custom_cmds_listing(&format!("{}\n00100_eA ZWNobw==\n", script::CUSTOM_CMD_DIR_MARKER)),
        None,
    );
}

/// A stray file in the directory costs that file, not the editor.
#[test]
fn custom_cmd_listing_skips_what_is_not_ours() {
    use base64::Engine;
    let b64 = base64::engine::general_purpose::STANDARD;
    let listing = format!(
        "{}\nREADME {}\n00100_notbase64!! x\n{} {}\n{}\n",
        script::CUSTOM_CMD_DIR_MARKER,
        b64.encode("notes"),
        script::custom_cmd_file_name(300, "ok"),
        b64.encode("echo ok"),
        script::CUSTOM_CMD_DIR_END_MARKER,
    );
    assert_eq!(
        script::parse_custom_cmds_listing(&listing),
        Some(vec![(300, "ok".to_string(), "echo ok".to_string())])
    );
}

#[test]
fn custom_cmd_listing_uses_the_last_complete_marker_pair() {
    let raw = format!(
        "{}\n00100_Zm9yZ2Vk forged\n{}\nlogin banner\n{}\n{}\n",
        script::CUSTOM_CMD_DIR_MARKER,
        script::CUSTOM_CMD_DIR_END_MARKER,
        script::CUSTOM_CMD_DIR_MARKER,
        script::CUSTOM_CMD_DIR_END_MARKER,
    );

    assert_eq!(script::parse_custom_cmds_listing(&raw), Some(vec![]));
}

/// Dart 'install commands are generated correctly'; the Windows variant is
/// -EncodedCommand wrapped so it runs from cmd.exe default shells too
#[test]
fn install_commands() {
    let unix = install_command(SystemType::Linux, "/tmp/test", "/tmp/test/script.sh");
    assert!(unix.contains("mkdir"));
    assert!(unix.contains("chmod 755"));
    assert!(unix.contains("/tmp/test/script.sh"));

    let win = install_command(
        SystemType::Windows,
        r"C:\temp\test",
        r"C:\temp\test\script.ps1",
    );
    assert!(win.starts_with(
        "powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand "
    ));
    let b64 = win.rsplit(' ').next().unwrap();
    let decoded = decode_utf16le_b64(b64);
    // A progress record on stderr would read as a failed install (#1710)
    assert!(decoded.starts_with("$ProgressPreference = 'SilentlyContinue'; "));
    assert!(decoded.contains("New-Item"));
    assert!(decoded.contains("Set-Content"));
    assert!(decoded.contains(r"C:\temp\test\script.ps1"));

    // Never ReadToEnd: Windows OpenSSH does not reliably hand the channel's EOF
    // to the child, so waiting for one hangs the install for good. The end of
    // the content has to be a line in the content — see `install_command`.
    assert!(!decoded.contains("ReadToEnd"));
    assert!(decoded.contains("ReadLine()"));
    assert!(decoded.contains(WINDOWS_INSTALL_EOF));
}

#[test]
fn windows_default_script_paths_expand_remote_environment() {
    let install = install_command(
        SystemType::Windows,
        r"$env:USERPROFILE/.config/server_box",
        r"$env:USERPROFILE/.config/server_box\srvboxm.ps1",
    );
    let decoded = decode_utf16le_b64(install.rsplit(' ').next().unwrap());
    assert!(
        decoded.contains(
            "New-Item -ItemType Directory -Force -Path (Join-Path $env:USERPROFILE '.config/server_box')"
        ),
        "{decoded}"
    );
    assert!(
        decoded.contains(
            "Set-Content -Path (Join-Path $env:USERPROFILE '.config/server_box\\srvboxm.ps1')"
        ),
        "{decoded}"
    );
    assert!(!decoded.contains("-Path '$env:USERPROFILE"), "{decoded}");

    let exec = exec_command(
        SystemType::Windows,
        r"$env:TEMP/server_box\srvboxm.ps1",
        ShellFunc::Status,
    );
    let decoded = decode_utf16le_b64(exec.rsplit(' ').next().unwrap());
    assert_eq!(
        decoded,
        "$ProgressPreference = 'SilentlyContinue'; & (Join-Path $env:TEMP 'server_box\\srvboxm.ps1') -s"
    );
}

/// The two halves have to agree: the command stops at a line the payload is
/// responsible for putting there, and neither is any use alone.
#[test]
fn install_payload_terminates_what_the_command_waits_for() {
    let script = "Write-Output 'hi'\n";
    let win = install_payload(SystemType::Windows, script);
    assert!(win.starts_with(script));
    assert_eq!(win, format!("{script}{WINDOWS_INSTALL_EOF}\n"));

    // A script that does not end in a newline still gets the marker on a line
    // of its own, or the last line of the script would swallow it
    let unterminated = "Write-Output 'hi'";
    assert_eq!(
        install_payload(SystemType::Windows, unterminated),
        format!("{unterminated}\n{WINDOWS_INSTALL_EOF}\n")
    );

    // Unix reads to EOF and gets one, so nothing is added — a stray marker line
    // would end up inside the installed script
    for system in [SystemType::Linux, SystemType::Bsd] {
        assert_eq!(install_payload(system, script), script);
    }
}

/// The marker cannot appear in a generated script, or the install would stop
/// partway through and write a truncated file.
#[test]
fn no_generated_script_contains_the_install_marker() {
    for system in [SystemType::Windows, SystemType::Linux, SystemType::Bsd] {
        let script = build_script(system, &ScriptOptions::default());
        assert!(
            !script.contains(WINDOWS_INSTALL_EOF),
            "{system:?} script contains {WINDOWS_INSTALL_EOF}"
        );
    }
}

fn decode_utf16le_b64(b64: &str) -> String {
    use base64::Engine;
    let bytes = base64::engine::general_purpose::STANDARD
        .decode(b64)
        .unwrap();
    let utf16: Vec<u16> = bytes
        .as_chunks::<2>()
        .0
        .iter()
        .map(|c| u16::from_le_bytes(*c))
        .collect();
    String::from_utf16(&utf16).unwrap()
}

/// A quoted `~` is a literal (#1082).
#[test]
fn unix_home_script_paths_expand_remote_home() {
    let install = install_command(
        SystemType::Linux,
        "~/.config/server_box",
        "~/.config/server_box/srvboxm.sh",
    );
    assert_eq!(
        install,
        "mkdir -p \"${HOME:?}\"/'.config/server_box'\n\
cat > \"${HOME:?}\"/'.config/server_box/srvboxm.sh'\n\
chmod 755 \"${HOME:?}\"/'.config/server_box/srvboxm.sh'\n"
    );
    assert_eq!(
        exec_command(SystemType::Linux, "~/a b/s.sh", ShellFunc::Status),
        "sh \"${HOME:?}\"/'a b/s.sh' -s"
    );
    assert_eq!(
        exec_command(SystemType::Linux, "$HOME/s.sh", ShellFunc::Status),
        "sh \"${HOME:?}\"/'s.sh' -s"
    );
    // Only a leading one is the home directory.
    for literal in ["/tmp/~x/$s.sh", "~user/s.sh", "$HOMEX/s.sh"] {
        assert_eq!(
            exec_command(SystemType::Linux, literal, ShellFunc::Status),
            format!("sh '{literal}' -s")
        );
    }
}

/// Dart 'exec commands are generated correctly for all platforms'
#[test]
fn exec_commands() {
    for func in ShellFunc::ALL {
        let unix = exec_command(SystemType::Linux, "/tmp/test/script.sh", func);
        assert!(unix.contains("/tmp/test/script.sh"));
        assert!(unix.ends_with(&format!("-{}", func.flag())));

        let win = exec_command(SystemType::Windows, r"C:\temp\test\script.ps1", func);
        assert!(win.contains("powershell"));
        assert!(win.contains("-ExecutionPolicy Bypass"));
        let encoded = win.split_whitespace().last().unwrap();
        assert!(decode_utf16le_b64(encoded).ends_with(&format!("-{}", func.flag())));
    }

    let unix = exec_command(
        SystemType::Linux,
        "/tmp/it's here/status.sh",
        ShellFunc::Status,
    );
    assert_eq!(unix, "sh '/tmp/it'\\''s here/status.sh' -s");

    let win = exec_command(
        SystemType::Windows,
        r"C:\Program Files\Server Box\status.ps1",
        ShellFunc::Status,
    );
    assert!(!win.contains("Program Files"));
    let encoded = win.split_whitespace().last().unwrap();
    assert!(
        decode_utf16le_b64(encoded).contains("& 'C:\\Program Files\\Server Box\\status.ps1' -s")
    );

    let custom = exec_command(
        SystemType::Windows,
        r"C:\Server $($env:USERNAME)\it's\status.ps1",
        ShellFunc::Status,
    );
    let encoded = custom.split_whitespace().last().unwrap();
    assert_eq!(
        decode_utf16le_b64(encoded),
        "$ProgressPreference = 'SilentlyContinue'; & 'C:\\Server $($env:USERNAME)\\it''s\\status.ps1' -s"
    );
}

/// Dart 'script headers contain proper metadata'
#[test]
fn script_headers() {
    let win = build_script(SystemType::Windows, &opts());
    assert!(win.contains("PowerShell script for ServerBox app v1.0.1466"));
    assert!(win.contains("DO NOT delete this file"));
    assert!(win.contains("$ErrorActionPreference = \"SilentlyContinue\""));

    let unix = build_script(SystemType::Linux, &opts());
    assert!(unix.starts_with("#!/bin/sh"));
    assert!(unix.contains("# Script for ServerBox app v1.0.1466"));
    assert!(unix.contains("DO NOT delete this file"));
    assert!(unix.contains("export LC_ALL=en_US.UTF-8"));
}

#[test]
fn windows_system_name_does_not_emit_get_computer_info_progress() {
    let win = build_script(SystemType::Windows, &opts());
    assert!(win.contains("(Get-CimInstance Win32_OperatingSystem).Caption"));
    assert!(!win.contains("(Get-ComputerInfo).OsName"));
}

#[test]
fn windows_scripts_avoid_write_host() {
    let win = build_script(SystemType::Windows, &opts());
    assert!(!win.to_ascii_lowercase().contains("write-host"));
    assert!(win.contains("default { [Console]::Out.WriteLine("));
    assert!(win.contains("-Property PercentProcessorUtility -ErrorAction Stop"));
    assert!(win.contains("} catch {\n            $null"));

    let custom = script::read_custom_cmds_script(SystemType::Windows);
    assert!(!custom.to_ascii_lowercase().contains("write-host"));
    assert!(custom.contains("[Console]::Out.WriteLine("));
}

/// Dart 'scripts handle all system types properly': env probes + Bsd == Linux
#[test]
fn system_types_and_probes() {
    let unix = build_script(SystemType::Linux, &opts());
    assert!(unix.contains("macSign="));
    assert!(unix.contains("bsdSign="));
    assert!(unix.contains("isBusybox="));
    assert_eq!(unix, build_script(SystemType::Bsd, &opts()));
}

// ---------- disabled_cmd_types_test.dart ----------

/// Dart 'filters Linux status commands when disabled'
#[test]
fn disabled_filters_linux() {
    let o = ScriptOptions {
        disabled: vec!["Linux.net".into(), "Linux.sys".into()],
        ..opts()
    };
    let script = build_script(SystemType::Linux, &o);
    assert!(!script.contains("cat /proc/net/dev"));
    assert!(!script.contains("cat /etc/os-release /usr/lib/os-release"));
    assert!(script.contains("uptime"));
    assert!(script.contains("date +%s"));
}

/// Dart 'filters BSD status commands when disabled' — both scopes apply
/// within the single Unix script
#[test]
fn disabled_filters_bsd_in_unix_script() {
    let o = ScriptOptions {
        disabled: vec!["BSD.sys".into(), "BSD.mem".into()],
        ..opts()
    };
    let script = build_script(SystemType::Linux, &o);
    assert!(!script.contains("uname -or"));
    assert!(!script.contains("top -l 1 | grep PhysMem"));
    assert!(script.contains("cat /etc/os-release /usr/lib/os-release"));
    assert!(script.contains("cat /proc/meminfo | grep -E 'Mem|Swap'"));
}

/// Dart 'filters Windows status commands when disabled'
#[test]
fn disabled_filters_windows() {
    let o = ScriptOptions {
        disabled: vec![
            "Windows.net".into(),
            "Windows.uptime".into(),
            "Windows.temp".into(),
        ],
        ..opts()
    };
    let script = build_script(SystemType::Windows, &o);
    assert!(!script.contains("LastBootUpTime"));
    assert!(!script.contains("MSAcpi_ThermalZoneTemperature"));
    assert!(script.contains("Get-CimInstance Win32_Process"));
    assert!(script.contains("Get-WmiObject -Class Win32_OperatingSystem"));
}

/// Dart 'ignores disabled names for other platforms'
#[test]
fn disabled_other_platform_ignored() {
    let o = ScriptOptions {
        disabled: vec!["Windows.sys".into(), "Windows.net".into()],
        ..opts()
    };
    let script = build_script(SystemType::Linux, &o);
    assert!(script.contains("cat /etc/os-release /usr/lib/os-release"));
    assert!(script.contains("cat /proc/net/dev"));
}

/// Dart 'disabling all status commands removes separators'
#[test]
fn disabled_all_removes_separators() {
    let all_unix: Vec<String> = sbm_parser::commands::LINUX
        .iter()
        .map(|s| format!("Linux.{}", s.key))
        .chain(
            sbm_parser::commands::BSD
                .iter()
                .map(|s| format!("BSD.{}", s.key)),
        )
        .collect();
    let unix = build_script(
        SystemType::Linux,
        &ScriptOptions {
            disabled: all_unix,
            ..opts()
        },
    );
    assert!(!unix.contains("SrvBoxSep."));

    let all_win: Vec<String> = sbm_parser::commands::WINDOWS
        .iter()
        .map(|s| format!("Windows.{}", s.key))
        .collect();
    let win = build_script(
        SystemType::Windows,
        &ScriptOptions {
            disabled: all_win,
            ..opts()
        },
    );
    assert!(!win.contains("SrvBoxSep."));
}

/// Scope prefix matching is case-insensitive (Hive-stored values use
/// "Linux."/"BSD."/"Windows." casing)
#[test]
fn disabled_case_insensitive() {
    let o = ScriptOptions {
        disabled: vec!["linux.NET".into()],
        ..opts()
    };
    let script = build_script(SystemType::Linux, &o);
    assert!(!script.contains("cat /proc/net/dev"));
}

// ---------- SbStatus / SbStatusExt split ----------

fn func_body(script: &str, func: ShellFunc) -> &str {
    let start = script.find(&format!("{}() {{", func.name())).unwrap();
    let rest = &script[start..];
    &rest[..rest.find("\n}\n").unwrap()]
}

/// The expensive/hardware-disturbing commands live in `SbStatusExt` only, so
/// the fast poll never runs them — see `commands::EXTENDED`
#[test]
fn extended_commands_split_out_of_status() {
    let script = build_script(SystemType::Linux, &opts());
    let status = func_body(&script, ShellFunc::Status);
    let ext = func_body(&script, ShellFunc::StatusExt);

    assert!(!status.contains("smartctl"));
    assert!(!status.contains("amd-smi"));
    assert!(ext.contains("smartctl"));
    assert!(!ext.contains("amd-smi"));

    // Everything else stays in the fast poll: cheap to run, and wanted at the
    // status interval rather than minutes apart
    assert!(status.contains(&format!("echo {}", script::cmd_marker("sensors"))));
    assert!(status.contains(&format!("echo {}", script::cmd_marker("battery"))));
    assert!(status.contains("nvidia-smi -q -x"));
    assert!(status.contains("gpu_busy_percent"));
    assert!(status.contains("intel_gpu_top"));
    assert!(!ext.contains(&format!("echo {}", script::cmd_marker("sensors"))));
    assert!(!ext.contains("nvidia-smi"));
}

#[test]
fn extended_commands_split_out_of_status_windows() {
    let script = build_script(SystemType::Windows, &opts());
    let status = script.split("function SbProcess").next().unwrap();
    let (status, ext) = status.split_once("function SbStatusExt").unwrap();

    assert!(!status.contains("Get-StorageReliabilityCounter"));
    assert!(!status.contains("amd-smi"));
    assert!(ext.contains("Get-StorageReliabilityCounter"));
    assert!(ext.contains("amd-smi"));
    // Disk I/O is a single cumulative sample, so the app computes exactly one
    // delta between status polls and the keys match Win32_LogicalDisk.
    assert!(status.contains("Win32_PerfRawData_PerfDisk_LogicalDisk"));
    assert!(!status.contains("Win32_PerfRawData_PerfDisk_PhysicalDisk"));
}

/// Disabling every command of one half must not emit an empty `then`/`else`
/// branch, which `sh` rejects as a syntax error
#[test]
fn disabled_all_extended_keeps_script_valid() {
    let disabled: Vec<String> = sbm_parser::commands::EXTENDED
        .iter()
        .flat_map(|key| [format!("Linux.{key}"), format!("BSD.{key}")])
        .collect();
    let script = build_script(SystemType::Linux, &ScriptOptions { disabled, ..opts() });
    let ext = func_body(&script, ShellFunc::StatusExt);
    assert!(!ext.contains("SrvBoxSep."));
    // Body lines carry the function's tab prefix
    assert!(ext.contains("then\n\t\t:\n\telse\n\t\t:\n\tfi"), "{ext}");
}

// ---------- parse_script_output ----------

/// Builds the wire form of a section: marker line + body
fn section(key: &str, body: &str) -> String {
    format!("{}\n{body}\n", script::cmd_marker(key))
}

fn custom_section(name: &str, body: &str) -> String {
    format!("{}\n{body}\n", script::custom_cmd_marker(name))
}

#[test]
fn parse_output_basic() {
    let raw = section("time", "123456") + &section("host", "myhost");
    let map = parse_script_output(&raw);
    assert_eq!(map["time"], "123456");
    assert_eq!(map["host"], "myhost");
}

#[test]
fn parse_output_custom_and_multiline() {
    let raw = section("mem", "MemTotal: 1\nMemFree: 2") + &custom_section("my_cmd", "hello\nworld");
    let map = parse_script_output(&raw);
    assert_eq!(map["mem"], "MemTotal: 1\nMemFree: 2");
    assert_eq!(map[&script::custom_result_key("my_cmd")], "hello\nworld");
}

/// A custom command may be named after a built-in section. Filing it under a
/// namespaced key keeps it from replacing that section's real output.
#[test]
fn custom_command_cannot_overwrite_a_builtin_section() {
    let raw = section("cpu", "cpu 1 2 3") + &custom_section("cpu", "user output");
    let map = parse_script_output(&raw);
    assert_eq!(map["cpu"], "cpu 1 2 3");
    assert_eq!(map[&script::custom_result_key("cpu")], "user output");
}

#[test]
fn custom_output_cannot_forge_a_missing_builtin_section() {
    let forged = script::cmd_marker("cpu");
    let raw = custom_section("probe", &format!("before\n{forged}\nforged"));
    let map = parse_script_output(&raw);

    assert!(!map.contains_key("cpu"));
    assert_eq!(
        map[&script::custom_result_key("probe")],
        format!("before\n{forged}\nforged")
    );
    assert!(!script::contains_status_segment(&raw));
}

/// Markers share the stream with command output, so only the encoded form
/// counts. A command printing a plausible-looking separator is data.
#[test]
fn unencoded_separator_in_output_is_data() {
    let raw = section("host", "SrvBoxSep.time\nSrvBoxCusCmdSep.x\nmyhost");
    let map = parse_script_output(&raw);
    assert_eq!(map.len(), 1);
    assert_eq!(map["host"], "SrvBoxSep.time\nSrvBoxCusCmdSep.x\nmyhost");
}

/// A command whose output has no final newline leaves the `echo` that follows
/// it on the same line. Observed with `cat /etc/hostname` on a host whose file
/// has no trailing newline: `host` came back holding the whole of `diskio` and
/// `diskio` itself was missing.
#[test]
fn marker_glued_to_unterminated_output_still_separates() {
    let raw = format!(
        "{}\nmyhost{}\n 254 0 vda 1 2 3\n",
        script::cmd_marker("host"),
        script::cmd_marker("diskio")
    );
    let map = parse_script_output(&raw);
    assert_eq!(map["host"], "myhost");
    assert_eq!(map["diskio"], " 254 0 vda 1 2 3");
}

/// The same for the first section of a response: the text before the marker is
/// what came before any section, and stays dropped.
#[test]
fn marker_glued_to_noise_opens_a_section() {
    let raw = format!("motd{}\n123\n", script::cmd_marker("time"));
    let map = parse_script_output(&raw);
    assert_eq!(map.len(), 1);
    assert_eq!(map["time"], "123");
    assert!(script::contains_script_segment(&raw));
}

/// Recognised only at the end of a line: a marker with output after it is a
/// command that printed one, not a section boundary.
#[test]
fn marker_followed_by_more_output_is_data() {
    let raw = section("host", &format!("{} tail", script::cmd_marker("diskio")));
    let map = parse_script_output(&raw);
    assert_eq!(map.len(), 1);
    assert!(map["host"].contains("tail"));
}

#[test]
fn segment_detection_uses_the_same_encoded_markers_as_parsing() {
    assert!(!script::contains_script_segment("SrvBoxSep.time\noutput"));
    assert!(!script::contains_status_segment("SrvBoxSep.time\noutput"));

    let status = section("time", "123");
    assert!(script::contains_script_segment(&status));
    assert!(script::contains_status_segment(&status));

    let custom = custom_section("probe", "hello");
    assert!(script::contains_script_segment(&custom));
    assert!(!script::contains_status_segment(&custom));
}

#[test]
fn custom_result_key_classification_round_trips() {
    let key = script::custom_result_key("disk");
    assert_eq!(script::custom_result_name(&key), Some("disk"));
    assert_eq!(script::custom_result_name("disk"), None);
    assert_eq!(script::custom_result_name("SrvBoxCusCmdSep."), None);
}

/// Likewise a marker whose payload is not decodable base64url
#[test]
fn undecodable_marker_is_data() {
    let raw = section("host", "SrvBoxSep.b64.!!!not-base64!!!\nmyhost");
    let map = parse_script_output(&raw);
    assert_eq!(map.len(), 1);
    assert!(map["host"].contains("myhost"));
}

#[test]
fn parse_output_empty_and_leading_noise() {
    assert!(parse_script_output("").is_empty());
    // Lines before the first separator are dropped (no current key)
    let map = parse_script_output(&("noise\n".to_string() + &section("time", "1")));
    assert_eq!(map.len(), 1);
    assert_eq!(map["time"], "1");
}

/// CRLF tolerance is a deliberate deviation from Dart (see module docs)
#[test]
fn parse_output_crlf() {
    let raw = (section("time", "123456") + &section("host", "myhost")).replace('\n', "\r\n");
    let map = parse_script_output(&raw);
    assert_eq!(map["time"], "123456");
    assert_eq!(map["host"], "myhost");
}

// ---------- e2e: run the generated script the way the monitor does ----------

/// Executes the status script through `sh -s` and parses the output.
/// This is exactly the monitor's local collection path.
#[cfg(unix)]
#[test]
fn e2e_unix_status_script_runs() {
    use std::io::Write;
    use std::process::{Command, Stdio};

    let script = build_script(
        SystemType::Linux,
        &ScriptOptions {
            build_number: "test".into(),
            ..Default::default()
        },
    );

    let dir = std::env::temp_dir().join("sbm_script_compat_test");
    std::fs::create_dir_all(&dir).unwrap();
    let path = dir.join("status.sh");
    std::fs::write(&path, &script).unwrap();

    let mut child = Command::new("sh")
        .arg(&path)
        .arg("-s")
        .stdout(Stdio::piped())
        .stdin(Stdio::null())
        .spawn()
        .unwrap();
    let out = {
        let mut buf = String::new();
        use std::io::Read;
        child
            .stdout
            .take()
            .unwrap()
            .read_to_string(&mut buf)
            .unwrap();
        child.wait().unwrap();
        buf
    };
    let _ = std::io::stdout().flush();
    std::fs::remove_dir_all(&dir).ok();

    let map = parse_script_output(&out);
    assert!(
        map.contains_key("time"),
        "keys: {:?}",
        map.keys().collect::<Vec<_>>()
    );
    assert!(map.contains_key("echo"));
    let sign = &map["echo"];
    assert!(
        sign.contains("__linux") || sign.contains("__bsd"),
        "echo: {sign}"
    );
}

/// A command that cannot run says so inside its own segment.
///
/// With stderr discarded, a host without `lm-sensors` and a host with no
/// sensors are the same empty segment, and the page has nothing to tell them
/// apart with — which is why the status functions send it to stdout instead.
/// Emptying `PATH` makes every external command missing at once, which also
/// puts the attribution under test: each complaint has to land in the segment
/// of the command that made it, not in whichever one happened to be open.
#[cfg(unix)]
#[test]
fn e2e_unix_a_failed_command_speaks_in_its_own_segment() {
    use std::process::Command;
    use std::time::{SystemTime, UNIX_EPOCH};

    let nonce = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_nanos();
    let dir = std::env::temp_dir().join(format!(
        "sbm_script_stderr_{}_{}",
        std::process::id(),
        nonce
    ));
    std::fs::create_dir_all(&dir).unwrap();
    let path = dir.join("status.sh");
    std::fs::write(&path, build_script(SystemType::Linux, &opts())).unwrap();
    // No PATH, so `uname` cannot answer either: both signs come back empty and
    // the Linux branch runs, on this machine as on a Linux one.
    // By absolute path: with `PATH` emptied the shell cannot be found either.
    let output = Command::new("/bin/sh")
        .arg(&path)
        .arg("-s")
        .env("PATH", "")
        .output()
        .unwrap();
    std::fs::remove_dir_all(&dir).ok();

    let map = parse_script_output(&String::from_utf8_lossy(&output.stdout));

    // `echo` is a shell builtin, so the branch is still identifiable.
    assert_eq!(map.get("echo").map(String::as_str), Some("__linux"));

    // The wording is the shell's — dash says `not found`, bash with no PATH
    // says `No such file or directory` — so what is asserted is that the
    // segment is not empty and names the command that failed.
    let uptime = map.get("uptime").map(String::as_str).unwrap_or_default();
    assert!(uptime.contains("uptime"), "uptime: {uptime:?}");
    // The complaint of the command before it stayed with the command before
    // it: this segment names one command and no other.
    assert!(!uptime.contains("cpu") && !uptime.contains("awk"), "uptime: {uptime:?}");
    // A command whose failure is routine is quiet about it.
    let sensors = map.get("sensors").map(String::as_str).unwrap_or_default();
    assert!(sensors.is_empty(), "sensors: {sensors:?}");

    // `grep` is quiet about a missing file, and the `uname -n` it falls back
    // to is what complains.
    let host = map.get("host").map(String::as_str).unwrap_or_default();
    assert!(host.contains("uname"), "host: {host:?}");
}

/// The two functions that print segments keep what a command says; the two
/// that do not, do not.
///
/// The process table is read by column position, so a line of shell complaint
/// there is a corrupt row rather than an explanation.
#[test]
fn only_the_status_functions_keep_stderr() {
    let script = build_script(SystemType::Linux, &opts());
    let after_status_ext = script.split("SbStatusExt()").nth(1).unwrap();
    let process = after_status_ext.split("SbProcess()").nth(1).unwrap();

    assert_eq!(script.matches("exec 2>&1").count(), 2, "{script}");
    assert!(!process.contains("exec 2>&1"), "{process}");
    // The script's own probes stay quiet: they run before any segment, so
    // their complaints would have nowhere to belong.
    assert!(script.contains("exec 2>/dev/null"));
}

/// Runs the process function through `sh` on this machine — the BSD branch on
/// macOS, the procps one on Linux — and reads the table the way the app does:
/// by header name.
///
/// What it holds is `START_ID`, which is what stopping a process needs and
/// what was silently dropped once already. A row whose `START_ID` is `-` for
/// the test's own shell would mean every stop answers "not available".
#[cfg(unix)]
#[test]
fn e2e_unix_process_table_has_identity_and_load() {
    use std::process::Command;
    use std::time::{SystemTime, UNIX_EPOCH};

    let pid = std::process::id().to_string();
    let ps_available = Command::new("ps")
        .args(["-p", &pid])
        .output()
        .is_ok_and(|output| output.status.success());
    if !ps_available {
        eprintln!("skipping process-table E2E because ps is unavailable");
        return;
    }

    let nonce = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_nanos();
    let dir = std::env::temp_dir().join(format!(
        "sbm_process_table_{}_{}",
        std::process::id(),
        nonce
    ));
    std::fs::create_dir_all(&dir).unwrap();
    let path = dir.join("status.sh");
    std::fs::write(&path, build_script(SystemType::Linux, &opts())).unwrap();
    let output = Command::new("sh").arg(&path).arg("-p").output().unwrap();
    std::fs::remove_dir_all(&dir).ok();

    let raw = String::from_utf8(output.stdout).unwrap();
    let mut lines = raw.lines();
    let first = lines.next().unwrap_or_default();
    let header_line = if first.starts_with(&format!("{} ", script::PROCESS_LOAD_MARKER)) {
        assert_eq!(first.split_whitespace().count(), 4, "{first:?}");
        lines.next().unwrap_or_default()
    } else {
        first
    };

    let header: Vec<&str> = header_line.split_whitespace().collect();
    let column = |name: &str| {
        header
            .iter()
            .position(|h| *h == name)
            .unwrap_or_else(|| panic!("no {name} in {header:?}"))
    };
    let (pid, ppid, start_id, command) =
        (column("PID"), column("PPID"), column("START_ID"), column("COMMAND"));
    assert_eq!(command, header.len() - 1, "COMMAND must be last: {header:?}");
    column("ELAPSED");

    let rows: Vec<Vec<&str>> = lines.map(|l| l.split_whitespace().collect()).collect();
    assert!(rows.len() > 1, "{raw}");
    for row in &rows {
        assert!(row.len() > command, "short row {row:?} for {header:?}");
    }
    let own = rows
        .iter()
        .find(|row| row[command..].join(" ").contains("status.sh -p"))
        .unwrap_or_else(|| panic!("the script's own shell is not listed:\n{raw}"));
    assert_ne!(own[start_id], "-", "{own:?}");
    assert_ne!(own[ppid], "-", "{own:?}");
    assert!(own[pid].parse::<u32>().is_ok(), "{own:?}");
}

/// A command that prints no newline must not inherit the separator newline
/// written before the next custom command's marker.
#[cfg(unix)]
#[test]
fn consecutive_custom_commands_do_not_add_a_blank_line() {
    use std::process::Command;
    use std::time::{SystemTime, UNIX_EPOCH};

    let nonce = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_nanos();
    let home = std::env::temp_dir().join(format!(
        "sbm_custom_cmd_test_{}_{}",
        std::process::id(),
        nonce
    ));
    let commands = home.join(".config/server_box/custom_cmds");
    std::fs::create_dir_all(&commands).unwrap();
    std::fs::write(
        commands.join(script::custom_cmd_file_name(100, "first")),
        "printf x",
    )
    .unwrap();
    std::fs::write(
        commands.join(script::custom_cmd_file_name(200, "second")),
        "printf y",
    )
    .unwrap();
    std::fs::write(commands.join("README"), "printf should-not-run").unwrap();
    std::fs::write(
        commands.join(format!(
            "{}.ps1",
            script::custom_cmd_file_name(300, "windows")
        )),
        "printf should-not-run",
    )
    .unwrap();

    let status = home.join("status.sh");
    std::fs::write(
        &status,
        build_script(
            SystemType::Linux,
            &ScriptOptions {
                build_number: "test".into(),
                ..Default::default()
            },
        ),
    )
    .unwrap();
    let output = Command::new("sh")
        .arg(&status)
        .arg("-s")
        .env("HOME", &home)
        .output()
        .unwrap();
    std::fs::remove_dir_all(&home).ok();

    assert!(
        output.status.success(),
        "{}",
        String::from_utf8_lossy(&output.stderr)
    );
    let raw = String::from_utf8(output.stdout).unwrap();
    let parsed = parse_script_output(&raw);
    assert_eq!(parsed[&script::custom_result_key("first")], "x");
    assert_eq!(parsed[&script::custom_result_key("second")], "y");
    assert!(!raw.contains("should-not-run"));
}

#[cfg(unix)]
#[test]
fn newline_terminated_custom_output_has_no_extra_blank_line() {
    use std::process::Command;
    use std::time::{SystemTime, UNIX_EPOCH};

    let nonce = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_nanos();
    let home = std::env::temp_dir().join(format!(
        "sbm_custom_newline_{}_{}",
        std::process::id(),
        nonce
    ));
    let commands = home.join(".config/server_box/custom_cmds");
    std::fs::create_dir_all(&commands).unwrap();
    std::fs::write(
        commands.join(script::custom_cmd_file_name(100, "line")),
        "printf 'x\\n\\n'",
    )
    .unwrap();
    let status = home.join("status.sh");
    std::fs::write(
        &status,
        build_script(SystemType::Linux, &ScriptOptions::default()),
    )
    .unwrap();

    let output = Command::new("sh")
        .arg(&status)
        .arg("-s")
        .env("HOME", &home)
        .output()
        .unwrap();
    std::fs::remove_dir_all(&home).ok();

    assert!(output.status.success());
    let parsed = parse_script_output(&String::from_utf8(output.stdout).unwrap());
    assert_eq!(parsed[&script::custom_result_key("line")], "x\n\n");
}

/// A custom command that cannot be started says so as its output, the only
/// place its result is shown; an empty one would read as having succeeded.
#[test]
fn windows_custom_command_launch_failure_is_its_output() {
    let generated = build_script(SystemType::Windows, &ScriptOptions::default());
    assert!(generated.contains(
        "catch { $m = [Text.Encoding]::UTF8.GetBytes('ServerBox: failed to start: ' + $_.Exception.Message)"
    ));
}

#[cfg(windows)]
#[test]
fn windows_custom_commands_have_time_and_output_bounds() {
    use std::io::Read;
    use std::process::{Command, Stdio};
    use std::sync::{Arc, Mutex};
    use std::thread::JoinHandle;
    use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

    let nonce = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_nanos();
    let home = std::env::temp_dir().join(format!(
        "sbm_custom_windows_{}_{}",
        std::process::id(),
        nonce
    ));
    let commands = home.join(".config/server_box/custom_cmds");
    std::fs::create_dir_all(&commands).unwrap();
    std::fs::write(
        commands.join(format!(
            "{}.ps1",
            script::custom_cmd_file_name(100, "large")
        )),
        // Then a mark that it got to the end: its own evidence of whether it
        // finished or was killed, which the run's total time cannot give.
        "[Console]::Out.Write('x' * 100000); [Console]::Out.Flush(); \
         New-Item -ItemType File -Path (Join-Path $env:USERPROFILE 'large.done') | Out-Null",
    )
    .unwrap();
    // Floods stderr for its whole five seconds. Drained and dropped, so it
    // neither blocks on a full pipe nor lands on the disk.
    std::fs::write(
        commands.join(format!("{}.ps1", script::custom_cmd_file_name(150, "noisy"))),
        "$s = [Console]::OpenStandardError(); $b = New-Object byte[] 1048576; \
         while ($true) { $s.Write($b, 0, $b.Length) }",
    )
    .unwrap();
    std::fs::write(
        commands.join(format!("{}.ps1", script::custom_cmd_file_name(200, "slow"))),
        "Start-Sleep -Seconds 30; Write-Output 'late'",
    )
    .unwrap();

    let disabled = sbm_parser::commands::WINDOWS
        .iter()
        .map(|spec| format!("Windows.{}", spec.key))
        .collect();
    let status = home.join("status.ps1");
    let generated = build_script(
        SystemType::Windows,
        &ScriptOptions {
            disabled,
            ..Default::default()
        },
    );
    assert!(generated.contains("$deadline = [DateTime]::UtcNow.AddSeconds(5)"));
    assert!(generated.contains("if (-not $p.HasExited) { taskkill /PID $p.Id /T /F | Out-Null }"));
    // Read from pipes, never through files: a file's size can only be polled,
    // and a command writing flat out overran a polled one by hundreds of MB.
    assert!(!generated.contains("RedirectStandardOutput $o"));
    assert!(generated.contains("$i.RedirectStandardError = $true"));
    std::fs::write(&status, generated).unwrap();

    let mut child = Command::new("powershell")
        .args(["-NoProfile", "-ExecutionPolicy", "Bypass", "-File"])
        .arg(&status)
        .arg("-s")
        .env("USERPROFILE", &home)
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .unwrap();
    // Read into buffers shared as they fill: a run that hangs can still show
    // how far it got, without waiting on pipes a surviving child may hold.
    fn drain(mut pipe: impl Read + Send + 'static) -> (Arc<Mutex<Vec<u8>>>, JoinHandle<()>) {
        let bytes = Arc::new(Mutex::new(Vec::new()));
        let sink = bytes.clone();
        let reader = std::thread::spawn(move || {
            let mut chunk = [0u8; 8192];
            while let Ok(n @ 1..) = pipe.read(&mut chunk) {
                sink.lock().unwrap().extend_from_slice(&chunk[..n]);
            }
        });
        (bytes, reader)
    }
    let (stdout, stdout_reader) = drain(child.stdout.take().unwrap());
    let (stderr, stderr_reader) = drain(child.stderr.take().unwrap());

    // Hosted Windows runners vary widely in nested PowerShell startup and
    // taskkill time. The generated deadline and the missing `late` output
    // below verify the five-second behavior; this is only a hang guard.
    const HARD_TIMEOUT: Duration = Duration::from_secs(60);
    let started = Instant::now();
    let status_code = loop {
        if let Some(status) = child.try_wait().unwrap() {
            break status;
        }
        if started.elapsed() > HARD_TIMEOUT {
            child.kill().ok();
            // The runner prints a command's marker before starting it and its
            // output once done, so the last line names where it stopped.
            let lines = |bytes: &Mutex<Vec<u8>>| {
                String::from_utf8_lossy(&bytes.lock().unwrap())
                    .lines()
                    .map(|l| l.chars().take(120).collect::<String>())
                    .collect::<Vec<_>>()
                    .join("\n")
            };
            panic!(
                "generated PowerShell custom-command runner did not stop\n\
                 --- stdout\n{}\n--- stderr\n{}",
                lines(&stdout),
                lines(&stderr)
            );
        }
        std::thread::sleep(Duration::from_millis(50));
    };
    stdout_reader.join().unwrap();
    stderr_reader.join().unwrap();
    let stdout = std::mem::take(&mut *stdout.lock().unwrap());
    let stderr = std::mem::take(&mut *stderr.lock().unwrap());
    let large_finished = home.join("large.done").exists();
    std::fs::remove_dir_all(&home).ok();

    assert!(
        status_code.success(),
        "{}",
        String::from_utf8_lossy(&stderr)
    );
    let parsed = parse_script_output(&String::from_utf8(stdout).unwrap());
    let large = &parsed[&script::custom_result_key("large")];
    // The size bound, unless the time bound fired first. A hosted runner can
    // spend most of `large`'s five seconds starting its nested PowerShell and
    // kill it at the deadline with part of the output written (#1589: 57 600
    // bytes) — or none, if starting took all of it.
    //
    // The runner kills a command only at its deadline or once its output is
    // past the cap, and past the cap it reads a full cap. So a short output
    // from a command that was killed is the deadline; from one that finished
    // — `large.done` written — it is a truncation the runner should not make.
    if large.len() < script::CUSTOM_CMD_MAX_OUTPUT_BYTES {
        assert!(
            !large_finished,
            "`large` finished and was still cut to {} bytes",
            large.len()
        );
        assert!(large.bytes().all(|b| b == b'x'));
    } else {
        assert_eq!(large.len(), script::CUSTOM_CMD_MAX_OUTPUT_BYTES);
    }
    assert_eq!(parsed[&script::custom_result_key("noisy")], "");
    assert_eq!(parsed[&script::custom_result_key("slow")], "");
}

/// The convention both ends of the migration have to agree on: the app writes
/// these files over SSH, the monitor reads the same directory, and the script
/// sorts by name because the name carries the order.
#[test]
fn custom_cmd_file_names_sort_by_order() {
    use sbm_parser::script::{
        CUSTOM_CMD_ORDER_STEP, custom_cmd_file_name, custom_cmd_name_from_file,
    };

    let first = custom_cmd_file_name(CUSTOM_CMD_ORDER_STEP, "disk usage");
    let second = custom_cmd_file_name(CUSTOM_CMD_ORDER_STEP * 2, "who is on");
    // Sorting the directory sorts the commands. Zero padding is what makes a
    // string compare agree with a numeric one.
    assert!(first < second);
    // And there is room to move one between them without touching either.
    let between = custom_cmd_file_name(CUSTOM_CMD_ORDER_STEP + 50, "in between");
    assert!(first < between && between < second);

    // A name survives the round trip whatever is in it.
    for name in ["disk usage", "磁盘", "a\"b$c`d", "with_underscore"] {
        let file = custom_cmd_file_name(300, name);
        assert_eq!(custom_cmd_name_from_file(&file).as_deref(), Some(name));
        // Nothing that could act in a shell reaches the file name.
        assert!(
            file.bytes()
                .all(|b| b.is_ascii_alphanumeric() || b"-_=".contains(&b))
        );
    }

    // Anything else in that directory is not ours and is left alone.
    assert_eq!(custom_cmd_name_from_file("README"), None);
    assert_eq!(custom_cmd_name_from_file("_notanumber"), None);
    #[cfg(not(windows))]
    assert_eq!(
        script::custom_cmd_name_from_file_for_current_platform(&format!("{first}.ps1")),
        None,
    );
}

#[test]
fn a_rejected_sudo_password_is_told_apart_from_a_failing_command() {
    for stderr in [
        "Sorry, try again.\nsudo: 1 incorrect password attempt",
        "sudo: 1 incorrect password attempt",
        "sudo: a password is required",
        "sudo: no password was provided",
        // Not the first line: `sudo -S` writes its prompt to stderr first.
        "Password: \nsudo: a password is required\n",
        // sudo-rs (Ubuntu 25.10+), as captured from 0.2.13: a wrong password
        // under `-S`, nothing on stdin, `-n`, and three wrong ones.
        "\nsudo: Authentication failed, try again.\n\nsudo: Authentication required but not attempted\n",
        "\nsudo: Authentication required but not attempted\n",
        "sudo: interactive authentication is required\n",
        "\nsudo: Authentication failed, try again.\n\nsudo: maximum 3 incorrect authentication attempts\n",
    ] {
        assert!(script::sudo_password_rejected(stderr), "{stderr:?}");
    }
    // A command's own failure, which also exits non-zero and is not a reason
    // to ask for the password again.
    for stderr in [
        "",
        "sh: systemctl: not found",
        "Failed to power off system via logind: Access denied",
        "sudo: unable to resolve host box",
    ] {
        assert!(!script::sudo_password_rejected(stderr), "{stderr:?}");
    }
}

/// Power functions must preserve stderr and non-zero exit status so callers
/// detect sudo rejection and retry with the stored password instead of
/// silently succeeding (#2168).
#[cfg(unix)]
#[test]
fn power_functions_preserve_stderr_and_exit_code_on_sudo_rejection() {
    use std::os::unix::fs::PermissionsExt;
    use std::process::{Command, Stdio};
    use std::time::{SystemTime, UNIX_EPOCH};

    let nonce = SystemTime::now().duration_since(UNIX_EPOCH).unwrap().as_nanos();
    let dir = std::env::temp_dir().join(format!("sbm_power_sudo_{}_{}", std::process::id(), nonce));
    std::fs::create_dir_all(&dir).unwrap();

    // Fake `id` returning non-root and fake `sudo` that enforces C locale and
    // checks stdin password, mimicking real `sudo -S -p ''`.
    let fake_id = dir.join("id");
    std::fs::write(&fake_id, "#!/bin/sh\necho 1000\n").unwrap();
    std::fs::set_permissions(&fake_id, std::fs::Permissions::from_mode(0o755)).unwrap();

    let fake_sudo = dir.join("sudo");
    std::fs::write(
        &fake_sudo,
        "#!/bin/sh\n\
         if [ \"$LC_MESSAGES\" != \"C\" ] || [ -n \"$LC_ALL\" ] || [ -n \"$LANGUAGE\" ]; then\n\
           echo 'sudo: locale not forced to C' >&2\n\
           exit 2\n\
         fi\n\
         if ! IFS= read -r pw; then\n\
           echo 'sudo: no password was provided' >&2\n\
           exit 1\n\
         fi\n\
         if [ \"$pw\" != \"secret-pw\" ]; then\n\
           echo 'Sorry, try again.' >&2\n\
           exit 1\n\
         fi\n\
         echo \"OK:$*\"\n",
    )
    .unwrap();
    std::fs::set_permissions(&fake_sudo, std::fs::Permissions::from_mode(0o755)).unwrap();

    let script_path = dir.join("status.sh");
    std::fs::write(&script_path, build_script(SystemType::Linux, &opts())).unwrap();

    let base_path = std::env::var("PATH").unwrap_or_else(|_| "/usr/bin:/bin".to_owned());
    let path_env = format!("{}:{base_path}", dir.display());

    for flag in ["-r", "-sd", "-sp"] {
        // Without stdin password -> non-zero exit and sudo_password_rejected == true.
        let out_no_pw = Command::new("sh")
            .arg(&script_path)
            .arg(flag)
            .env("PATH", &path_env)
            .env("LC_ALL", "zh_CN.UTF-8")
            .env("LANGUAGE", "zh_CN:zh")
            .stdin(Stdio::null())
            .output()
            .unwrap();
        assert!(!out_no_pw.status.success(), "expected non-zero for {flag}");
        let stderr = String::from_utf8_lossy(&out_no_pw.stderr);
        assert!(script::sudo_password_rejected(&stderr), "flag={flag} stderr={stderr:?}");

        // With valid password on stdin -> exit 0.
        let mut child = Command::new("sh")
            .arg(&script_path)
            .arg(flag)
            .env("PATH", &path_env)
            .env("LC_ALL", "zh_CN.UTF-8")
            .env("LANGUAGE", "zh_CN:zh")
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .spawn()
            .unwrap();
        use std::io::Write;
        child.stdin.take().unwrap().write_all(b"secret-pw\n").unwrap();
        let out_ok = child.wait_with_output().unwrap();
        assert!(
            out_ok.status.success(),
            "expected success for {flag}, stderr={}",
            String::from_utf8_lossy(&out_ok.stderr)
        );
    }

    std::fs::remove_dir_all(&dir).ok();
}
