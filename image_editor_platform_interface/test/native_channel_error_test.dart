import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_editor_platform_interface/image_editor_platform_interface.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  final input = Uint8List.fromList(<int>[1, 2, 3]);
  final edited = Uint8List.fromList(<int>[4, 5, 6]);
  final edit = ImageEditorOption()..addOption(const ScaleOption(10, 10));

  tearDown(() {
    messenger.setMockMethodCallHandler(NativeChannel.channel, null);
  });

  final calls = <String, Future<Object> Function()>{
    'memoryToMemory': () => NativeChannel.memoryToMemory(input, edit),
    'fileToMemory': () => NativeChannel.fileToMemory('source', edit),
    'memoryToFile': () => NativeChannel.memoryToFile(input, edit, 'target'),
    'fileToFile': () => NativeChannel.fileToFile('source', edit, 'target'),
    'getCachePath': NativeChannel.getCachePath,
  };

  for (final entry in calls.entries) {
    test('${entry.key} rejects null replies with a useful HandleError',
        () async {
      messenger.setMockMethodCallHandler(NativeChannel.channel, (call) async {
        expect(call.method, entry.key);
        return null;
      });
      await expectLater(
        entry.value(),
        throwsA(isA<HandleError>().having(
          (e) => e.msg,
          'message',
          contains(entry.key),
        )),
      );
    });
    test('${entry.key} preserves explicit PlatformException', () async {
      messenger.setMockMethodCallHandler(NativeChannel.channel, (call) async {
        throw PlatformException(code: 'decode image error', message: 'details');
      });
      await expectLater(
        entry.value(),
        throwsA(isA<PlatformException>().having(
          (e) => e.code,
          'code',
          'decode image error',
        )),
      );
    });
  }

  test('successful typed replies remain unchanged', () async {
    messenger.setMockMethodCallHandler(NativeChannel.channel, (call) async {
      if (call.method.endsWith('ToMemory')) return edited;
      return 'target';
    });
    expect(await NativeChannel.memoryToMemory(input, edit), edited);
    expect(await NativeChannel.fileToMemory('source', edit), edited);
    expect(await NativeChannel.memoryToFile(input, edit, 'target'), 'target');
    expect(await NativeChannel.fileToFile('source', edit, 'target'), 'target');
    expect((await NativeChannel.getCachePath()).path, 'target');
  });

  test('ImageHandler exposes the descriptive error to its caller', () async {
    messenger.setMockMethodCallHandler(
        NativeChannel.channel, (_) async => null);
    await expectLater(
      ImageHandler.memory(input).handleAndGetUint8List(edit),
      throwsA(isA<HandleError>()),
    );
  });

  test('empty options bypass the method channel', () async {
    messenger.setMockMethodCallHandler(NativeChannel.channel, (_) async {
      fail('No method call expected for empty options');
    });
    final temp = Directory.systemTemp.createTempSync('image_editor_channel');
    try {
      final source = File('${temp.path}/source')..writeAsBytesSync(input);
      final target = File('${temp.path}/target');
      final noop = ImageEditorOption();
      expect(await NativeChannel.memoryToMemory(input, noop), input);
      expect(await NativeChannel.fileToMemory(source.path, noop), input);
      expect(await NativeChannel.memoryToFile(input, noop, target.path),
          target.path);
      expect(target.readAsBytesSync(), input);
      expect(await NativeChannel.fileToFile(source.path, noop, target.path),
          source.path);
    } finally {
      temp.deleteSync(recursive: true);
    }
  });
}
