import 'package:doremi_flutter/screens/tools/social_vault_screen.dart';
import 'package:doremi_flutter/services/social_vault_service.dart';
import 'package:doremi_flutter/theme/app_theme.dart';
import 'package:doremi_flutter/theme/theme_manager.dart';
import 'package:doremi_flutter/widgets/social_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  SocialVaultItem makeItem(
    String app,
    String relPath,
    String ext, {
    bool sourceExists = true,
  }) {
    return SocialVaultItem(
      id: '${app}_$relPath',
      app: app,
      name: relPath.split('/').last,
      originalName: relPath.split('/').last,
      relativePath: relPath,
      sourceRoot: app == 'snapchat'
          ? '/storage/emulated/0/DCIM/Snapchat'
          : '/storage/emulated/0/Android/media/org.telegram.messenger/Telegram',
      sourceLabel: app == 'snapchat' ? 'Snapchat (DCIM)' : 'Telegram',
      vaultPath: '/tmp/social/$relPath',
      ext: ext,
      size: 4096,
      sourceModifiedMs: 1700000000000,
      savedAtMs: 1700000001000,
      sha256: 'deadbeef12345678',
      sourceExists: sourceExists,
    );
  }

  test('SocialVaultItem classifies Telegram & Snapchat media cleanly', () {
    final tgVid = makeItem('telegram', 'Telegram Video/clip.mp4', 'mp4');
    final tgImg = makeItem('telegram', 'Telegram Images/pic.jpg', 'jpg');
    final tgGif = makeItem('telegram', 'Telegram Video/funny.gif', 'gif');
    final tgSticker = makeItem('telegram', 'Telegram Stickers/s1.webp', 'webp');
    final tgDoc = makeItem('telegram', 'Download/Telegram/contacts.vcf', 'vcf');
    final snapVid = makeItem('snapchat', 'Snapchat-123.mp4', 'mp4');
    final snapImg =
        makeItem('snapchat', 'Snapchat-456.jpg', 'jpg', sourceExists: false);

    expect(tgVid.primaryCategory, SocialMediaCategory.videos);
    expect(tgVid.isVideo, isTrue);
    expect(tgVid.isImage, isFalse);

    expect(tgImg.primaryCategory, SocialMediaCategory.images);
    expect(tgGif.primaryCategory, SocialMediaCategory.gifs);
    expect(tgSticker.primaryCategory, SocialMediaCategory.stickers);
    expect(tgDoc.primaryCategory, SocialMediaCategory.documents);

    expect(snapVid.isSnapchat, isTrue);
    expect(snapVid.primaryCategory, SocialMediaCategory.videos);
    expect(snapImg.primaryCategory, SocialMediaCategory.images);
    expect(snapImg.matchesCategory(SocialMediaCategory.removed), isTrue);
  });

  testWidgets('TelegramVaultScreen renders dedicated Telegram UI',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(ThemeManager.presets.first),
        home: const TelegramVaultScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Telegram Vault'), findsOneWidget);
    expect(find.byType(TelegramIcon), findsWidgets);
    expect(find.byType(SnapchatIcon), findsNothing);
  });

  testWidgets('SnapchatVaultScreen renders dedicated Snapchat UI',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(ThemeManager.presets.first),
        home: const SnapchatVaultScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Snapchat Vault'), findsOneWidget);
    expect(find.byType(SnapchatIcon), findsWidgets);
    expect(find.byType(TelegramIcon), findsNothing);
  });
}
