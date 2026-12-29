import 'package:doremi_flutter/screens/tools/deep_media_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const deepChannel = MethodChannel('com.doremi.doremi_flutter/deep_media');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(deepChannel, null);
  });

  group('DeepMediaItem.fromMap', () {
    test('classifies image, video, and audio items cleanly', () {
      final img = DeepMediaItem.fromMap({
        'path': '/storage/emulated/0/Xender/image/a.jpg',
        'name': 'a.jpg',
        'ext': 'JPG',
        'mediaType': 'image',
        'group': 'xender',
        'folder': 'Xender/image',
        'size': 2048,
        'modifiedMs': 1700000000000,
        'isHidden': false,
      });
      final vid = DeepMediaItem.fromMap({
        'path': '/storage/emulated/0/Water Park/clip.mp4',
        'name': 'clip.mp4',
        'ext': 'mp4',
        'mediaType': 'video',
        'group': 'albums',
        'folder': 'Water Park',
        'size': 102400,
        'modifiedMs': 1700000001000,
        'isHidden': false,
      });
      final aud = DeepMediaItem.fromMap({
        'path': '/storage/emulated/0/.SoundRecordRecycler/Standard Recordings/rec.m4a',
        'name': 'rec.m4a',
        'ext': 'm4a',
        'mediaType': 'audio',
        'group': 'recyclers',
        'folder': '.SoundRecordRecycler/Standard Recordings',
        'size': 4096,
        'modifiedMs': 1700000002000,
        'isHidden': true,
      });

      expect(img.isImage, isTrue);
      expect(img.isVideo, isFalse);
      expect(img.isAudio, isFalse);
      expect(img.ext, 'jpg');

      expect(vid.isVideo, isTrue);
      expect(vid.isImage, isFalse);

      expect(aud.isAudio, isTrue);
      expect(aud.isHidden, isTrue);
      expect(aud.group, 'recyclers');
    });
  });

  testWidgets('DeepMediaScreen renders separate header, groups and access report',
      (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(deepChannel, (call) async {
      if (call.method == 'scanDeepMedia') {
        return {
          'hasAllFiles': true,
          'truncated': false,
          'groupCounts': {'recyclers': 1, 'xender': 1},
          'items': [
            {
              'path': '/storage/emulated/0/.SoundRecordRecycler/r.m4a',
              'name': 'r.m4a',
              'ext': 'm4a',
              'mediaType': 'audio',
              'group': 'recyclers',
              'folder': '.SoundRecordRecycler',
              'size': 4096,
              'modifiedMs': 1700000002000,
              'isHidden': true,
            },
            {
              'path': '/storage/emulated/0/Xender/video/v.mp4',
              'name': 'v.mp4',
              'ext': 'mp4',
              'mediaType': 'video',
              'group': 'xender',
              'folder': 'Xender/video',
              'size': 81920,
              'modifiedMs': 1700000001000,
              'isHidden': false,
            },
          ],
        };
      }
      if (call.method == 'getAccessReport') {
        return {
          'hasAllFiles': true,
          'storageRoot': '/storage/emulated/0',
          'accessible': [
            {
              'path': '/storage/emulated/0/.SoundRecordRecycler',
              'exists': true,
              'readable': true,
            }
          ],
          'restricted': [
            {
              'path': '/data/data/*',
              'reason': 'Android app sandbox (root required)',
            }
          ],
        };
      }
      return null;
    });

    await tester.pumpWidget(const MaterialApp(home: DeepMediaScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Hidden & Extra Media'), findsOneWidget);
    expect(find.textContaining('All Sources'), findsOneWidget);
    expect(find.textContaining('Recyclers'), findsOneWidget);
    expect(find.textContaining('Xender'), findsOneWidget);
    expect(find.byTooltip('Android Access Report'), findsOneWidget);
  });
}
