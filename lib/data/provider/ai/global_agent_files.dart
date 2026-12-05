part of 'global_agent_tools.dart';

/// What the file tools say when there is no file backend available on this host.
const _noFileBackend = LlmException(
  'No file transport is available for this host. Use run_shell_command instead '
  '— `cat path` to read, and a heredoc into `tee path` to write.',
);

extension GlobalAgentFileTools on GlobalAgentToolService {
  Future<AgentToolExecutionResult> readFile(AgentCommand proposal) async {
    final watch = Stopwatch()..start();
    try {
      final handle = await _shellFor(proposal);
      final exec = handle.exec;
      final serverId = handle.serverId;
      final path = proposal.path;
      if (path == null) throw const LlmException('path is required');
      if (exec is LocalExec) {
        return await _readLocalFile(proposal, watch, path, exec);
      }
      final openBackend = handle.openFileBackend;
      if (openBackend == null) throw _noFileBackend;
      final backend = await openBackend();
      try {
        _requireCurrent(handle);
        final entry = await backend.stat(path);
        _requireCurrent(handle);
        if (entry == null) throw LlmException('No such file: $path');
        if (entry.isDir) throw LlmException('$path is a directory, not a file.');
        final size = entry.size;
        final bytes = BytesBuilder(copy: false);
        // Bounded per chunk. The SFTP path this replaced read with an explicit
        // `.timeout(_sftpTimeout)`, and the backends do not bound a read of
        // their own — deliberately, since a transfer watches its own progress —
        // so without this a remote that stops sending holds the Agent's turn
        // open with nothing able to end it.
        await for (final chunk in backend.read(path).timeout(
          GlobalAgentToolService._sftpTimeout,
        )) {
          bytes.add(chunk);
          // One byte past the limit is enough to know it was exceeded, and
          // stopping here is what keeps a log file the model asked for from
          // being pulled across in full before being thrown away.
          if (bytes.length > GlobalAgentToolService.maxReadBytes) break;
        }
        _requireCurrent(handle);
        final data = bytes.takeBytes();
        final exceeded = data.length > GlobalAgentToolService.maxReadBytes;
        final truncated =
            exceeded ||
            (size != null && size > GlobalAgentToolService.maxReadBytes);
        final visible = exceeded
            ? data.sublist(0, GlobalAgentToolService.maxReadBytes)
            : data;
        return AgentToolExecutionResult(
          toolName: proposal.toolName,
          serverId: serverId,
          summary: truncated
              ? 'Read the first ${GlobalAgentToolService.maxReadBytes} bytes of $path.'
              : 'Read $path.',
          succeeded: true,
          duration: watch.elapsed,
          truncated: truncated,
          data: {
            'path': path,
            'size_bytes': size,
            'content': utf8.decode(visible, allowMalformed: true),
          },
        );
      } finally {
        await backend.close();
      }
    } finally {
      watch.stop();
    }
  }

  /// Where a path the model wrote actually is.
  ///
  /// On the host they are the same string. Inside the Linux userland they are
  /// not: these tools are `dart:io` on the host and never enter the guest, so
  /// `/etc/hosts` would be the device's rather than Alpine's — and `read_file`
  /// is the one tool that is deliberately not reviewed before it runs, on the
  /// grounds that reading a file is not a command.
  ///
  /// A path that leaves the rootfs is refused rather than clamped. `..` is
  /// resolved inside the guest first, so this only rejects what a symlink out
  /// of the rootfs would reach — and a clamped path would be a different file
  /// than the one the model named.
  Future<String> _localPath(
    String path,
    LocalExec exec, {
    bool forWrite = false,
  }) async {
    final host = await exec.hostPathOf(path, forWrite: forWrite);
    if (host == null) {
      throw LlmException(
        'This device only exposes its Linux userland, and $path is not inside '
        'it. Use a path within the container.',
      );
    }
    return host;
  }

  /// The same two tools on this device.
  ///
  /// Host files use `dart:io`. Guest files run a fixed, quoted helper inside
  /// the guest instead: resolving a host path and opening it later leaves a
  /// check/use window where a concurrent guest command can swap a parent for
  /// an outside symlink. Same limits as the remote tools either way.
  Future<AgentToolExecutionResult> _readLocalFile(
    AgentCommand proposal,
    Stopwatch watch,
    String path,
    LocalExec exec,
  ) async {
    if (exec.inRootfs) {
      return _readGuestFile(proposal, watch, path, exec);
    }
    final file = File(await _localPath(path, exec));
    final int size;
    final Uint8List raw;
    try {
      // Asked by doing it, not by `exists()` first. That probe answers false
      // both for a file that is not there and for one under a directory this
      // process may not traverse, so a refusal was reported to the model as an
      // absence — and a model told a file does not exist goes and creates it.
      size = await file.length();
      // Always use a bounded read so a file growing after `length()` cannot
      // pull unbounded bytes into memory. One byte past the cap detects
      // truncation regardless of what `length()` saw.
      raw = await _firstBytes(file, GlobalAgentToolService.maxReadBytes + 1);
    } on PathNotFoundException {
      throw LlmException('No such file on this device: $path');
    }
    final exceeded = raw.length > GlobalAgentToolService.maxReadBytes;
    final truncated = exceeded || size > GlobalAgentToolService.maxReadBytes;
    final data = exceeded
        ? raw.sublist(0, GlobalAgentToolService.maxReadBytes)
        : raw;
    return AgentToolExecutionResult(
      toolName: proposal.toolName,
      serverId: null,
      summary: truncated
          ? 'Read the first ${GlobalAgentToolService.maxReadBytes} bytes of $path on this device.'
          : 'Read $path on this device.',
      succeeded: true,
      duration: watch.elapsed,
      truncated: truncated,
      data: {
        'path': path,
        'size_bytes': size,
        'content': utf8.decode(data, allowMalformed: true),
      },
    );
  }

  Future<AgentToolExecutionResult> _readGuestFile(
    AgentCommand proposal,
    Stopwatch watch,
    String path,
    LocalExec exec,
  ) async {
    // A directory and a missing path have exit codes of their own: reading a
    // directory reported as "no such file" told the model to create a path
    // that already exists. The SSH side tells the two apart too.
    final result = await exec.run(
      files.filesCappedReadCommand(
        path: path,
        maxBytes: GlobalAgentToolService.maxReadBytes,
      ),
    );
    if (result.outputIncomplete) {
      throw const LlmException(
        'The Linux userland returned incomplete file data.',
      );
    }
    final [isDirExit, missingExit] = files.filesCappedReadExits();
    if (result.exitCode == isDirExit) {
      throw LlmException('$path is a directory, not a file.');
    }
    if (result.exitCode == missingExit) {
      throw LlmException('No such file on this device: $path');
    }
    if (result.exitCode != 0) {
      throw LlmException(
        result.stderr.trim().isEmpty
            ? 'Could not read $path inside the Linux userland.'
            : result.stderr.trim(),
      );
    }

    final files.CappedRead read;
    try {
      read = files.filesParseCappedRead(
        output: result.stdout,
        maxBytes: GlobalAgentToolService.maxReadBytes,
      );
    } on String catch (e) {
      throw LlmException('The Linux userland returned $e.');
    }
    final size = read.size;
    final data = read.data;
    final truncated = size > GlobalAgentToolService.maxReadBytes;
    return AgentToolExecutionResult(
      toolName: proposal.toolName,
      serverId: null,
      summary: truncated
          ? 'Read the first ${GlobalAgentToolService.maxReadBytes} bytes of $path on this device.'
          : 'Read $path on this device.',
      succeeded: true,
      duration: watch.elapsed,
      truncated: truncated,
      data: {
        'path': path,
        'size_bytes': size,
        'content': utf8.decode(data, allowMalformed: true),
      },
    );
  }

  Future<Uint8List> _firstBytes(File file, int count) async {
    final handle = await file.open();
    try {
      return await handle.read(count);
    } finally {
      await handle.close();
    }
  }

  Future<AgentToolExecutionResult> _writeLocalFile(
    AgentCommand proposal,
    Stopwatch watch,
    String path,
    Uint8List bytes,
    LocalExec exec,
  ) async {
    if (bytes.length > GlobalAgentToolService.maxWriteBytes) {
      throw const LlmException(
        'File content exceeds the ${GlobalAgentToolService.maxWriteBytes} byte Agent limit.',
      );
    }
    if (exec.inRootfs) {
      return _writeGuestFile(proposal, watch, path, bytes, exec);
    }
    final host = await _localPath(path, exec, forWrite: true);
    final existingMode = await _existingPosixMode(host);
    // Written beside the target and moved onto it, the way the remote one is:
    // a write that fails halfway leaves the original file rather than half of
    // a new one.
    final temporary = File('$host.${ShortId.generate()}.tmp');
    // An exclusive create that failed found someone else's file there.
    await temporary.create(exclusive: true);
    try {
      if (Platform.isLinux || Platform.isMacOS) {
        await _setPosixMode(temporary.path, 0x180); // 0600
      }
      await temporary.writeAsBytes(bytes, flush: true);
      if (existingMode != null && (Platform.isLinux || Platform.isMacOS)) {
        await _setPosixMode(temporary.path, existingMode);
      }
      await temporary.rename(host);
    } catch (_) {
      try {
        await temporary.delete();
      } catch (_) {
        // Best effort (gone once renamed); the failure below is what the
        // caller needs.
      }
      rethrow;
    }
    return AgentToolExecutionResult(
      toolName: proposal.toolName,
      serverId: null,
      summary: 'Wrote ${bytes.length} bytes to $path on this device.',
      succeeded: true,
      duration: watch.elapsed,
      data: {'path': path, 'bytes_written': bytes.length},
    );
  }

  Future<AgentToolExecutionResult> _writeGuestFile(
    AgentCommand proposal,
    Stopwatch watch,
    String path,
    Uint8List bytes,
    LocalExec exec,
  ) async {
    // Staged beside the target and moved onto it: a directory is refused
    // rather than having the copy filed inside it, and an existing file keeps
    // its mode instead of taking the staged copy's umask.
    final result = await exec.run(
      files.filesAtomicWriteCommand(path: path),
      stdin: base64.encode(bytes),
    );
    if (result.outputIncomplete || result.exitCode != 0) {
      throw LlmException(
        result.stderr.trim().isEmpty
            ? 'Could not write $path inside the Linux userland.'
            : result.stderr.trim(),
      );
    }
    return AgentToolExecutionResult(
      toolName: proposal.toolName,
      serverId: null,
      summary: 'Wrote ${bytes.length} bytes to $path on this device.',
      succeeded: true,
      duration: watch.elapsed,
      data: {'path': path, 'bytes_written': bytes.length},
    );
  }

  Future<AgentToolExecutionResult> writeFile(AgentCommand proposal) async {
    final watch = Stopwatch()..start();
    try {
      final handle = await _shellFor(proposal);
      final exec = handle.exec;
      final serverId = handle.serverId;
      final path = proposal.path;
      final content = proposal.arguments['content'];
      if (path == null) throw const LlmException('path is required');
      if (content is! String) throw const LlmException('content is required');
      final bytes = Uint8List.fromList(utf8.encode(content));
      if (exec is LocalExec) {
        return await _writeLocalFile(proposal, watch, path, bytes, exec);
      }
      final openBackend = handle.openFileBackend;
      if (openBackend == null) throw _noFileBackend;
      if (bytes.length > GlobalAgentToolService.maxWriteBytes) {
        throw const LlmException(
          'File content exceeds the ${GlobalAgentToolService.maxWriteBytes} byte Agent limit.',
        );
      }
      final backend = await openBackend();
      try {
        _requireCurrent(handle);
        // The staging file, the mode carried onto it and the rename over it were
        // written out here; the backend does all three, and removes its own
        // leftovers when the write fails.
        // Only this deadline, not a timeout inside the backend (one before
        // any byte left): `close` below cancels the transfer, but the server
        // may have committed it already.
        await backend
            .write(
              path,
              () => Stream<List<int>>.value(bytes),
              size: bytes.length,
            )
            .timeout(
              GlobalAgentToolService._operationTimeout,
              onTimeout: () => throw LlmException(
                'Writing $path timed out; it may or may not have been '
                'written. Read it back before retrying.',
              ),
            );
        // After, not only before. The write is the long await here, and a server
        // edited while it ran is one whose result must not be reported under the
        // new name — `close` below still ends the channel either way.
        _requireCurrent(handle);
        return AgentToolExecutionResult(
          toolName: proposal.toolName,
          serverId: serverId,
          summary: 'Wrote ${bytes.length} bytes to $path.',
          succeeded: true,
          duration: watch.elapsed,
          data: {'path': path, 'bytes_written': bytes.length},
        );
      } finally {
        // One call where there were three: the backend owns the handle, the
        // staging path and the session, and closing it is what ends whichever of
        // them are still open — including an `scp` channel that is mid-open, for
        // a caller that gave up on the `.timeout` above.
        await backend.close();
      }
    } finally {
      watch.stop();
    }
  }

  Future<int?> _existingPosixMode(String host) async {
    if (!Platform.isLinux && !Platform.isMacOS) return null;
    final stat = await FileStat.stat(host);
    if (stat.type == FileSystemEntityType.notFound) return null;
    return stat.mode & 0xfff;
  }

  Future<void> _setPosixMode(String path, int mode) async {
    final octal = (mode & 0xfff).toRadixString(8).padLeft(4, '0');
    final result = await Process.run('chmod', ['--', octal, path]);
    if (result.exitCode != 0) {
      throw FileSystemException(
        'chmod $octal failed: ${result.stderr}'.trim(),
        path,
      );
    }
  }
}
