import 'package:doremi_flutter/screens/tools/whatsapp_vault_screen.dart';
import 'package:doremi_flutter/services/whatsapp_vault_service.dart';
import 'package:doremi_flutter/theme/app_theme.dart';
import 'package:doremi_flutter/theme/theme_manager.dart';
import 'package:doremi_flutter/widgets/whatsapp_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WhatsAppVaultItem makeItem(
    String relPath,
    String ext, {
    bool sourceExists = true,
    bool detectedFromMagic = false,
  }) {
    return WhatsAppVaultItem(
      id: relPath,
      name: relPath.split('/').last,
      originalName: relPath.split('/').last,
      relativePath: relPath,
      sourceRoot: WhatsAppVaultService.primaryWhatsAppPath,
      sourceLabel: 'WhatsApp',
      vaultPath: '/tmp/vault/$relPath',
      ext: ext,
      rawExt: detectedFromMagic ? 'tmp' : ext,
      detectedFromMagic: detectedFromMagic,
      size: 2048,
      sourceModifiedMs: 1700000000000,
      savedAtMs: 1700000001000,
      sha256: 'abcdef1234567890',
      sourceExists: sourceExists,
      isReplacedHistory: false,
    );
  }

  test('WhatsAppVaultItem classifies all 7 WhatsApp folders properly', () {
    final status = makeItem('media/.Statuses/vid1.mp4', 'mp4');
    final profile =
        makeItem('Media/WhatsApp Profile Photos/friend.jpg', 'jpg');
    final sticker = makeItem('Media/WhatsApp Stickers/STK-01.webp', 'webp');
    final stickerThumb = makeItem('.StickerThumbs/st_01.webp', 'webp');
    final thumb = makeItem('.Thumbs/th_01.jpg', 'jpg');
    final trash = makeItem('.trash/del_01.jpg', 'jpg');
    final sharedTmpRaw = makeItem('.Shared/raw_cache.tmp', 'tmp');
    final sharedTmpImg = makeItem('.Shared/recovered.tmp.jpg', 'jpg',
        detectedFromMagic: true);
    final img = makeItem('media/WhatsApp Images/IMG-01.jpg', 'jpg');
    final vid = makeItem('Media/WhatsApp Video/VID-01.mp4', 'mp4');
    final voice =
        makeItem('Media/WhatsApp Voice Notes/202601/PTT-01.opus', 'opus');
    final doc = makeItem('Media/WhatsApp Documents/report.pdf', 'pdf');
    final backup = makeItem('Backups/wallpapers.backup.crypt14', 'crypt14');
    final db = makeItem('Databases/msgstore.db.crypt14', 'crypt14');
    final removed =
        makeItem('Media/.Statuses/old.jpg', 'jpg', sourceExists: false);

    expect(status.primaryCategory, WaVaultCategory.statuses);
    expect(profile.primaryCategory, WaVaultCategory.profilePics);
    expect(sticker.primaryCategory, WaVaultCategory.stickers);
    expect(stickerThumb.matchesCategory(WaVaultCategory.thumbs), isTrue);
    expect(stickerThumb.matchesCategory(WaVaultCategory.stickers), isTrue);
    expect(thumb.matchesCategory(WaVaultCategory.thumbs), isTrue);
    expect(trash.primaryCategory, WaVaultCategory.trash);
    expect(sharedTmpRaw.primaryCategory, WaVaultCategory.shared);
    expect(sharedTmpRaw.isUseful, isFalse);
    expect(sharedTmpImg.primaryCategory, WaVaultCategory.shared);
    expect(sharedTmpImg.isUseful, isTrue);
    expect(img.primaryCategory, WaVaultCategory.images);
    expect(vid.primaryCategory, WaVaultCategory.videos);
    expect(voice.primaryCategory, WaVaultCategory.audio);
    expect(doc.primaryCategory, WaVaultCategory.documents);
    expect(backup.primaryCategory, WaVaultCategory.backups);
    expect(db.primaryCategory, WaVaultCategory.backups);
    expect(removed.matchesCategory(WaVaultCategory.removedFromWa), isTrue);
    expect(status.matchesCategory(WaVaultCategory.removedFromWa), isFalse);
    expect(voice.parentFolderName, '202601');
    expect(db.folderPath, 'Databases');
    expect(sharedTmpRaw.topFolder, '.Shared');
  });

  testWidgets('WhatsAppVaultScreen renders icon, summary and all 7 folder cards',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildTheme(ThemeManager.presets.first),
        home: const WhatsAppVaultScreen(initialCategory: WaVaultCategory.folders),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('WhatsApp Vault'), findsOneWidget);
    expect(find.byType(WhatsAppIcon), findsWidgets);
    expect(find.text('All 7 WhatsApp Folders Status'), findsOneWidget);
    for (final name in WhatsAppVaultService.coreFolderNames) {
      expect(find.text(name), findsOneWidget);
    }

    final chipBar = find
        .byWidgetPredicate(
          (w) => w is ListView && w.scrollDirection == Axis.horizontal,
        )
        .first;
    await tester.drag(chipBar, const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.drag(chipBar, const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.drag(chipBar, const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Removed from WA'), findsOneWidget);
  });
}
