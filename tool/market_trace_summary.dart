import 'dart:io';

import 'package:fyp/core/diagnostics/market_trace_aggregation.dart';

const _usage =
    '''Usage: dart run tool/market_trace_summary.dart --input <path> [--csv <path>] [--markdown <path>]

Summarize local [market-trace] log lines into deterministic CSV and Markdown.''';

Future<void> main(List<String> arguments) async {
  try {
    String? inputPath;
    String? csvPath;
    String? markdownPath;
    for (var index = 0; index < arguments.length; index++) {
      switch (arguments[index]) {
        case '--help':
          if (arguments.length == 1) {
            stdout.writeln(_usage);
            return;
          }
          _usageError();
        case '--input':
          inputPath = _valueAfter(arguments, ++index);
        case '--csv':
          csvPath = _valueAfter(arguments, ++index);
        case '--markdown':
          markdownPath = _valueAfter(arguments, ++index);
        default:
          _usageError();
      }
    }
    if (inputPath == null) {
      _usageError();
    }

    try {
      final lines = await File(inputPath).readAsLines();
      final summary = MarketTraceAggregator.aggregate(lines);
      if (csvPath != null) {
        await File(csvPath).writeAsString(summary.toCsv());
      }
      if (markdownPath != null) {
        await File(markdownPath).writeAsString(summary.toMarkdown());
      }
      if (csvPath == null && markdownPath == null) {
        stdout.write(summary.toMarkdown());
      }
    } on FileSystemException {
      stderr.writeln('Unable to read or write a local file.');
      stderr.writeln(_usage);
      exitCode = 64;
    } on FormatException {
      stderr.writeln('Invalid market trace input.');
      stderr.writeln(_usage);
      exitCode = 65;
    }
  } on _UsageException {
    return;
  }
}

String _valueAfter(List<String> arguments, int index) {
  if (index >= arguments.length || arguments[index].startsWith('--')) {
    _usageError();
  }
  return arguments[index];
}

Never _usageError() {
  stderr.writeln(_usage);
  exitCode = 64;
  throw const _UsageException();
}

class _UsageException implements Exception {
  const _UsageException();
}
