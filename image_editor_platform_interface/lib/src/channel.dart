import 'dart:io';
// ignore: unnecessary_import
import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'error.dart';
import 'option/edit_options.dart';

/// Wrapper for [MethodChannel].
class NativeChannel {
  const NativeChannel._();

  /// The channel for use native method.
  static const MethodChannel channel = MethodChannel(
    'com.fluttercandies/image_editor',
  );

  /// Get the cache directory path.
  static Future<Directory> getCachePath() async {
    final path = await _invokeRequiredResult<String>('getCachePath');
    return Directory(path);
  }

  /// Handle memory source and get file result.
  static Future<String> memoryToFile(
    Uint8List memory,
    ImageEditorOption option,
    String targetPath,
  ) async {
    if (option.options.isEmpty || option.canIgnore) {
      return (File(targetPath)..writeAsBytesSync(memory)).path;
    }
    return _invokeRequiredResult<String>('memoryToFile', {
      'image': memory,
      'target': targetPath,
      'options': option.toJson(),
      'fmt': option.outputFormat.toJson(),
    });
  }

  /// Handle memory source and get memory result.
  static Future<Uint8List> memoryToMemory(
    Uint8List memory,
    ImageEditorOption option,
  ) async {
    if (option.options.isEmpty || option.canIgnore) {
      return memory;
    }

    return _invokeRequiredResult<Uint8List>('memoryToMemory', {
      'image': memory,
      'options': option.toJson(),
      'fmt': option.outputFormat.toJson(),
    });
  }

  /// Handle file source and get memory result.
  static Future<Uint8List> fileToMemory(
    String path,
    ImageEditorOption option,
  ) async {
    if (option.options.isEmpty || option.canIgnore) {
      return File(path).readAsBytesSync();
    }

    return _invokeRequiredResult<Uint8List>('fileToMemory', {
      'src': path,
      'options': option.toJson(),
      'fmt': option.outputFormat.toJson(),
    });
  }

  /// Handle file source and get file result.
  static Future<String> fileToFile(
    String src,
    ImageEditorOption option,
    String target,
  ) async {
    if (option.options.isEmpty || option.canIgnore) {
      return src;
    }

    return _invokeRequiredResult<String>('fileToFile', {
      'src': src,
      'target': target,
      'options': option.toJson(),
      'fmt': option.outputFormat.toJson(),
    });
  }

  // A native success envelope can contain null (for example, if the iOS
  // image encoder returns nil). These methods promise a non-null result.
  // Preserve the platform's explicit errors, but make missing results useful
  // to callers instead of triggering an implicit nullability TypeError.
  static Future<T> _invokeRequiredResult<T extends Object>(
    String method, [
    Object? arguments,
  ]) async {
    final T? result = await channel.invokeMethod<T>(method, arguments);
    if (result == null) {
      throw HandleError('$method returned no result');
    }
    return result;
  }
}
