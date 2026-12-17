import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Executes Python add-ons using Chaquopy on Android and CPython on desktop.
class PythonRuntimeService {
  static const MethodChannel _androidChannel =
      MethodChannel('shinestream/python');

  Future<dynamic> execute({
    required String pluginPath,
    required Map<String, dynamic> request,
    required bool approved,
  }) async {
    if (!approved) {
      throw StateError('Python add-on execution requires explicit approval.');
    }
    if (Platform.isAndroid) {
      final raw = await _androidChannel.invokeMethod<String>('execute', {
        'pluginPath': pluginPath,
        'requestJson': jsonEncode(request),
        'approved': true,
      });
      if (raw == null) {
        throw StateError('The Android Python runtime returned no response.');
      }
      return jsonDecode(raw);
    }
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      return _executeDesktop(pluginPath, request);
    }
    throw UnsupportedError(
      'The Python add-on runtime is not supported on ' +
          Platform.operatingSystem + '.',
    );
  }

  Future<dynamic> _executeDesktop(
    String pluginPath,
    Map<String, dynamic> request,
  ) async {
    final hostPath = await _materializeHost();
    final candidates = await _pythonCandidates();
    Object? lastError;
    for (final candidate in candidates) {
      try {
        final process = await Process.start(
          candidate.$1,
          [...candidate.$2, hostPath, pluginPath],
          workingDirectory: pluginPath,
          runInShell: false,
        );
        process.stdin.write(jsonEncode(request));
        await process.stdin.flush();
        await process.stdin.close();
        final stdoutFuture = process.stdout.transform(utf8.decoder).join();
        final stderrFuture = process.stderr.transform(utf8.decoder).join();
        final exitCode = await process.exitCode;
        final stdout = await stdoutFuture;
        final stderr = await stderrFuture;
        if (exitCode != 0) {
          final detail = stderr.trim();
          throw ProcessException(
            candidate.$1,
            candidate.$2,
            detail.isEmpty ? stdout.trim() : detail,
            exitCode,
          );
        }
        final output = stdout.trim();
        if (output.isEmpty) {
          throw StateError('Python add-on returned an empty response.');
        }
        return jsonDecode(output);
      } catch (error) {
        lastError = error;
        if (error is FormatException || error is StateError) rethrow;
      }
    }
    throw StateError(
      'Could not start the ShineStream Python runtime. Package CPython beside '
      'the desktop app under "python/" or install Python 3.11 and add it to '
      'PATH. Last error: $lastError',
    );
  }

  Future<String> _materializeHost() async {
    final support = await getApplicationSupportDirectory();
    final runtimeDirectory =
        Directory(p.join(support.path, 'shinestream', 'runtime'));
    await runtimeDirectory.create(recursive: true);
    final hostFile =
        File(p.join(runtimeDirectory.path, 'shinestream_host.py'));
    final data = await rootBundle.load('assets/python/shinestream_host.py');
    await hostFile.writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      flush: true,
    );
    return hostFile.path;
  }

  Future<List<(String, List<String>)>> _pythonCandidates() async {
    final executableDirectory = File(Platform.resolvedExecutable).parent;
    final support = await getApplicationSupportDirectory();
    final paths = <String>[];
    if (Platform.isWindows) {
      paths.addAll([
        p.join(executableDirectory.path, 'python', 'python.exe'),
        p.join(executableDirectory.path, 'data', 'python', 'python.exe'),
        p.join(support.path, 'shinestream', 'python', 'python.exe'),
      ]);
    } else if (Platform.isMacOS) {
      paths.addAll([
        p.join(executableDirectory.path, '..', 'Frameworks', 'python', 'bin', 'python3'),
        p.join(executableDirectory.path, 'python', 'bin', 'python3'),
        p.join(support.path, 'shinestream', 'python', 'bin', 'python3'),
      ]);
    } else {
      paths.addAll([
        p.join(executableDirectory.path, 'python', 'bin', 'python3'),
        p.join(executableDirectory.path, 'lib', 'python', 'bin', 'python3'),
        p.join(support.path, 'shinestream', 'python', 'bin', 'python3'),
      ]);
    }
    final candidates = <(String, List<String>)>[];
    for (final path in paths) {
      if (await File(path).exists()) candidates.add((path, const []));
    }
    if (Platform.isWindows) {
      candidates.add(('python.exe', const []));
      candidates.add(('py.exe', const ['-3']));
    } else {
      candidates.add(('python3', const []));
    }
    return candidates;
  }
}
