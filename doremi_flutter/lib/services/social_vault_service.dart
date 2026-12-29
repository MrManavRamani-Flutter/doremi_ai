import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/vault_trash_sheet.dart';

enum SocialAppFilter {
  all('All'),
  telegram('Telegram'),
  snapchat('Snapchat');

  final String label;
  const SocialAppFilter(this.label);
}

enum SocialMediaCategory {
  all('All'),
  videos('Videos'),
  images('Images'),
  gifs('GIFs'),
  stickers('Stickers'),
  audio('Audio'),
  documents('Documents'),
  removed('Removed'),
  other('Other');

  final String label;
  const SocialMediaCategory(this.label);
}

class SocialSourceInfo {
  final String id;
  final String app; // "telegram" | "snapchat"
  final String label;
  final String path;
  final bool exists;
  final bool readable;
  final int itemCount;

  const SocialSourceInfo({
    required this.id,
    required this.app,
    required this.label,
    required this.path,
    required this.exists,
    required this.readable,
    required this.itemCount,
  });

  factory SocialSourceInfo.fromMap(Map<String, dynamic> m) => SocialSourceInfo(
        id: m['id']?.toString() ?? '',
        app: m['app']?.toString() ?? 'telegram',
        label: m['label']?.toString() ?? '',
        path: m['path']?.toString() ?? '',
        exists: m['exists'] == true,
        readable: m['readable'] == true,
        itemCount: (m['itemCount'] as num?)?.toInt() ?? 0,
      );
}

class SocialVaultItem {
  final String id;
  final String app; // "telegram" | "snapchat"
  final String name;
  final String originalName;
  final String relativePath;
  final String sourceRoot;
  final String sourceLabel;
  final String vaultPath;
  final String ext;
  final String rawExt;
  final bool detectedFromMagic;
  final int size;
  final int sourceModifiedMs;
  final int savedAtMs;
  final String sha256;
  final bool sourceExists;

  const SocialVaultItem({
    required this.id,
    required this.app,
    required this.name,
    this.originalName = '',
    required this.relativePath,
    required this.sourceRoot,
    required this.sourceLabel,
    required this.vaultPath,
    required this.ext,
    this.rawExt = '',
    this.detectedFromMagic = false,
    required this.size,
    required this.sourceModifiedMs,
    required this.savedAtMs,
    required this.sha256,
    required this.sourceExists,
  });

  factory SocialVaultItem.fromMap(Map<String, dynamic> m) {
    final extVal = (m['ext']?.toString() ?? '').toLowerCase();
    final nameVal = m['name']?.toString() ?? '';
    return SocialVaultItem(
      id: m['id']?.toString() ?? '',
      app: m['app']?.toString() ?? 'telegram',
      name: nameVal,
      originalName: m['originalName']?.toString() ?? nameVal,
      relativePath: m['relativePath']?.toString() ?? '',
      sourceRoot: m['sourceRoot']?.toString() ?? '',
      sourceLabel: m['sourceLabel']?.toString() ?? '',
      vaultPath: m['vaultPath']?.toString() ?? '',
      ext: extVal,
      rawExt: (m['rawExt']?.toString() ?? extVal).toLowerCase(),
      detectedFromMagic: m['detectedFromMagic'] == true,
      size: (m['size'] as num?)?.toInt() ?? 0,
      sourceModifiedMs: (m['sourceModifiedMs'] as num?)?.toInt() ?? 0,
      savedAtMs: (m['savedAtMs'] as num?)?.toInt() ?? 0,
      sha256: m['sha256']?.toString() ?? '',
      sourceExists: m['sourceExists'] != false,
    );
  }

  static const Set<String> videoExts = {
    'mp4', 'mkv', 'mov', 'avi', 'webm', '3gp', 'm4v', 'flv', 'ts', 'wmv',
  };
  static const Set<String> imageExts = {
    'jpg', 'jpeg', 'png', 'webp', 'heic', 'heif', 'avif', 'bmp',
  };
  static const Set<String> audioExts = {
    'mp3', 'wav', 'm4a', 'aac', 'ogg', 'flac', 'opus', 'wma', 'amr', 'mid',
  };
  static const Set<String> docExts = {
    'pdf', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 'txt', 'csv',
    'json', 'xml', 'html', 'md', 'zip', 'rar', '7z', 'apk', 'vcf', 'log',
  };

  bool get isTelegram => app == 'telegram';
  bool get isSnapchat => app == 'snapchat';

  bool get isGif =>
      ext == 'gif' || relativePath.toLowerCase().contains('gif');

  bool get isSticker =>
      ext == 'tgs' ||
      (ext == 'webp' &&
          (relativePath.toLowerCase().contains('sticker') || isTelegram)) ||
      relativePath.toLowerCase().contains('sticker');

  bool get isVideo => !isGif && videoExts.contains(ext);
  bool get isImage =>
      !isVideo && !isGif && !isSticker && imageExts.contains(ext);
  bool get isRasterPreviewable =>
      ext == 'gif' || imageExts.contains(ext);
  bool get isAudio => !isVideo && !isImage && !isGif && audioExts.contains(ext);
  bool get isDocument =>
      !isVideo && !isImage && !isGif && !isAudio && docExts.contains(ext);

  SocialMediaCategory get primaryCategory {
    if (isGif && (ext == 'gif' || !videoExts.contains(ext))) {
      return SocialMediaCategory.gifs;
    }
    if (isSticker) return SocialMediaCategory.stickers;
    if (isVideo || (isGif && videoExts.contains(ext))) {
      return isGif ? SocialMediaCategory.gifs : SocialMediaCategory.videos;
    }
    if (isImage) return SocialMediaCategory.images;
    if (isAudio) return SocialMediaCategory.audio;
    if (isDocument) return SocialMediaCategory.documents;
    return SocialMediaCategory.other;
  }

  bool matchesApp(SocialAppFilter filter) {
    switch (filter) {
      case SocialAppFilter.all:
        return true;
      case SocialAppFilter.telegram:
        return isTelegram;
      case SocialAppFilter.snapchat:
        return isSnapchat;
    }
  }

  bool matchesCategory(SocialMediaCategory cat) {
    switch (cat) {
      case SocialMediaCategory.all:
        return true;
      case SocialMediaCategory.removed:
        return !sourceExists;
      default:
        return primaryCategory == cat;
    }
  }

  int get displayTimeMs => sourceModifiedMs > 0 ? sourceModifiedMs : savedAtMs;
}

class SocialVaultService extends ChangeNotifier {
  static final SocialVaultService _instance = SocialVaultService._internal();
  factory SocialVaultService() => _instance;
  SocialVaultService._internal();

  static const _channel =
      MethodChannel('com.doremi.doremi_flutter/social_vault');
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');

  static const _prefAutoSync = 'social_vault_auto_sync_v1';
  static const _prefTgAutoSync = 'social_tg_auto_sync_v1';
  static const _prefSnapAutoSync = 'social_snap_auto_sync_v1';
  static const _prefLastSyncMs = 'social_vault_last_sync_ms_v1';

  bool _initialized = false;
  bool _hasAllFiles = false;
  bool _isSyncing = false;
  bool _loadingItems = false;
  bool _tgAutoSyncEnabled = true;
  bool _snapAutoSyncEnabled = true;

  String _syncingApp = '';
  String _vaultPath = '';
  String _currentFolder = '';
  String _lastError = '';
  int _lastSyncMs = 0;
  int _tgLastSyncMs = 0;
  int _snapLastSyncMs = 0;
  int _totalBytes = 0;
  int _removedCount = 0;
  int _tombstoneCount = 0;
  int _tgTrashCount = 0;
  int _snapTrashCount = 0;

  int _scanned = 0;
  int _copied = 0;
  int _skipped = 0;
  int _failed = 0;
  int _copiedBytes = 0;

  List<SocialSourceInfo> _sources = [];
  List<SocialVaultItem> _items = [];
  Timer? _pollTimer;

  bool get initialized => _initialized;
  bool get hasAllFiles => _hasAllFiles;
  bool get isSyncing => _isSyncing;
  bool get loadingItems => _loadingItems;
  bool get autoSyncEnabled => _tgAutoSyncEnabled || _snapAutoSyncEnabled;
  bool get tgAutoSyncEnabled => _tgAutoSyncEnabled;
  bool get snapAutoSyncEnabled => _snapAutoSyncEnabled;
  bool autoSyncEnabledFor(String app) =>
      app == 'snapchat' ? _snapAutoSyncEnabled : _tgAutoSyncEnabled;

  String get syncingApp => _syncingApp;
  String get vaultPath => _vaultPath;
  String get currentFolder => _currentFolder;
  String get lastError => _lastError;
  int get lastSyncMs => _lastSyncMs;
  int get tgLastSyncMs => _tgLastSyncMs;
  int get snapLastSyncMs => _snapLastSyncMs;
  int lastSyncMsFor(String app) =>
      app == 'snapchat' ? _snapLastSyncMs : _tgLastSyncMs;
  int get totalBytes => _totalBytes;
  int get removedCount => _removedCount;
  int get tombstoneCount => _tombstoneCount;
  int get tgTrashCount => _tgTrashCount;
  int get snapTrashCount => _snapTrashCount;
  int trashCountFor(String app) =>
      app == 'snapchat' ? _snapTrashCount : _tgTrashCount;

  int get scanned => _scanned;
  int get copied => _copied;
  int get skipped => _skipped;
  int get failed => _failed;
  int get copiedBytes => _copiedBytes;

  List<SocialSourceInfo> get sources => _sources;
  List<SocialVaultItem> get items => _items;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final legacyAuto = prefs.getBool(_prefAutoSync) ?? true;
    _tgAutoSyncEnabled = prefs.getBool(_prefTgAutoSync) ?? legacyAuto;
    _snapAutoSyncEnabled = prefs.getBool(_prefSnapAutoSync) ?? legacyAuto;
    _lastSyncMs = prefs.getInt(_prefLastSyncMs) ?? 0;
    _initialized = true;
    await refreshSourcesAndStatus();
    await loadItems();
  }

  Future<void> setAutoSyncFor(String app, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    if (app == 'snapchat') {
      _snapAutoSyncEnabled = value;
      await prefs.setBool(_prefSnapAutoSync, value);
    } else {
      _tgAutoSyncEnabled = value;
      await prefs.setBool(_prefTgAutoSync, value);
    }
    notifyListeners();
  }

  Future<void> setAutoSyncEnabled(bool value) async {
    _tgAutoSyncEnabled = value;
    _snapAutoSyncEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefAutoSync, value);
    await prefs.setBool(_prefTgAutoSync, value);
    await prefs.setBool(_prefSnapAutoSync, value);
    notifyListeners();
  }

  Future<void> refreshSourcesAndStatus() async {
    try {
      final detect = await _channel.invokeMapMethod<String, dynamic>(
        'detectSourcePaths',
      );
      if (detect != null) {
        _hasAllFiles = detect['hasAllFiles'] == true;
        _vaultPath = detect['vaultPath']?.toString() ?? _vaultPath;
        final rawSources = (detect['sources'] as List<dynamic>?) ?? [];
        _sources = rawSources
            .map((e) => SocialSourceInfo.fromMap(
                Map<String, dynamic>.from(e as Map)))
            .toList();
      }
      final status = await _channel.invokeMapMethod<String, dynamic>(
        'getVaultStatus',
      );
      if (status != null) {
        _applyStatus(status);
        if (_isSyncing) _ensurePolling();
      }
    } on MissingPluginException {
      _hasAllFiles = false;
    } catch (_) {}
    notifyListeners();
  }

  void _applyStatus(Map<String, dynamic> status) {
    _isSyncing = status['isSyncing'] == true;
    _syncingApp = status['syncingApp']?.toString() ?? '';
    _hasAllFiles = status['hasAllFiles'] == true;
    _vaultPath = status['vaultPath']?.toString() ?? _vaultPath;
    _totalBytes = (status['totalBytes'] as num?)?.toInt() ?? _totalBytes;
    _removedCount = (status['removedCount'] as num?)?.toInt() ?? _removedCount;
    _tombstoneCount =
        (status['tombstoneCount'] as num?)?.toInt() ?? _tombstoneCount;
    _tgTrashCount =
        (status['telegramTrashCount'] as num?)?.toInt() ?? _tgTrashCount;
    _snapTrashCount =
        (status['snapchatTrashCount'] as num?)?.toInt() ?? _snapTrashCount;
    _tgLastSyncMs = (status['tgLastSyncMs'] as num?)?.toInt() ?? _tgLastSyncMs;
    _snapLastSyncMs =
        (status['snapLastSyncMs'] as num?)?.toInt() ?? _snapLastSyncMs;
    _scanned = (status['scanned'] as num?)?.toInt() ?? 0;
    _copied = (status['copied'] as num?)?.toInt() ?? 0;
    _skipped = (status['skipped'] as num?)?.toInt() ?? 0;
    _failed = (status['failed'] as num?)?.toInt() ?? 0;
    _copiedBytes = (status['copiedBytes'] as num?)?.toInt() ?? 0;
    _currentFolder = status['currentFolder']?.toString() ?? '';
    _lastError = status['lastError']?.toString() ?? '';
    final finishedMs = (status['lastSyncFinishedMs'] as num?)?.toInt() ?? 0;
    if (finishedMs > _lastSyncMs) {
      _lastSyncMs = finishedMs;
      SharedPreferences.getInstance().then((p) {
        p.setInt(_prefLastSyncMs, finishedMs);
      });
    }
  }

  Future<void> loadItems() async {
    _loadingItems = true;
    notifyListeners();
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'listVaultItems',
      );
      if (res != null) {
        _vaultPath = res['vaultPath']?.toString() ?? _vaultPath;
        _totalBytes = (res['totalBytes'] as num?)?.toInt() ?? 0;
        _removedCount = (res['removedCount'] as num?)?.toInt() ?? 0;
        _tombstoneCount = (res['tombstoneCount'] as num?)?.toInt() ?? 0;
        _tgLastSyncMs = (res['tgLastSyncMs'] as num?)?.toInt() ?? _tgLastSyncMs;
        _snapLastSyncMs =
            (res['snapLastSyncMs'] as num?)?.toInt() ?? _snapLastSyncMs;
        final rawItems = (res['items'] as List<dynamic>?) ?? [];
        _items = rawItems
            .map((e) =>
                SocialVaultItem.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList()
          ..sort((a, b) => b.displayTimeMs.compareTo(a.displayTimeMs));
      }
    } on MissingPluginException {
      _items = [];
    } catch (_) {}
    _loadingItems = false;
    notifyListeners();
  }

  Future<bool> startSync({String? targetApp}) async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'startSync',
        targetApp == null ? null : {'targetApp': targetApp},
      );
      if (res != null && res['started'] == true) {
        _isSyncing = true;
        _syncingApp = targetApp ?? 'all';
        _lastError = '';
        _ensurePolling();
        notifyListeners();
        return true;
      }
      final err = res?['error']?.toString() ?? '';
      if (err == 'all_files_required') {
        _hasAllFiles = false;
        _lastError = 'All Files Access permission is required.';
      } else if (err == 'already_syncing') {
        _isSyncing = true;
        _ensurePolling();
      } else if (err.isNotEmpty) {
        _lastError = err;
      }
      notifyListeners();
    } on MissingPluginException {
      _lastError = 'Available on Android device.';
      notifyListeners();
    } catch (e) {
      _lastError = e.toString();
      notifyListeners();
    }
    return false;
  }

  Future<void> cancelSync() async {
    try {
      await _channel.invokeMethod('cancelSync');
    } catch (_) {}
  }

  void _ensurePolling() {
    if (_pollTimer != null && _pollTimer!.isActive) return;
    _pollTimer = Timer.periodic(const Duration(milliseconds: 500), (_) async {
      try {
        final status = await _channel.invokeMapMethod<String, dynamic>(
          'getVaultStatus',
        );
        if (status == null) return;
        final wasSyncing = _isSyncing;
        _applyStatus(status);
        notifyListeners();
        if (wasSyncing && !_isSyncing) {
          _pollTimer?.cancel();
          _pollTimer = null;
          await loadItems();
        }
      } catch (_) {
        _pollTimer?.cancel();
        _pollTimer = null;
      }
    });
  }

  Future<void> autoSyncIfEnabled() async {
    try {
      if (!_initialized) await initialize();
      if (!_hasAllFiles || _isSyncing) return;
      if (_tgAutoSyncEnabled && _snapAutoSyncEnabled) {
        await startSync();
      } else if (_tgAutoSyncEnabled) {
        await startSync(targetApp: 'telegram');
      } else if (_snapAutoSyncEnabled) {
        await startSync(targetApp: 'snapchat');
      }
    } catch (_) {}
  }

  Future<List<VaultTrashEntry>> listTrashItems({String? targetApp}) async {
    try {
      final raw = await _channel.invokeListMethod<dynamic>(
        'listTrashItems',
        targetApp == null ? null : {'targetApp': targetApp},
      );
      if (raw == null) return [];
      return raw
          .map((e) =>
              VaultTrashEntry.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<int> restoreTrashItems(List<String> ids) async {
    if (ids.isEmpty) return 0;
    try {
      final count = await _channel.invokeMethod<int>(
            'restoreTrashItems',
            {'ids': ids},
          ) ??
          0;
      await loadItems();
      return count;
    } catch (_) {
      return 0;
    }
  }

  Future<({int deletedCount, int freedBytes})> emptyTrash({
    List<String>? ids,
    String? targetApp,
  }) async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'emptyTrash',
        {'ids': ids, 'targetApp': targetApp},
      );
      final count = (res?['deletedCount'] as num?)?.toInt() ?? 0;
      final freed = (res?['freedBytes'] as num?)?.toInt() ?? 0;
      await refreshSourcesAndStatus();
      return (deletedCount: count, freedBytes: freed);
    } catch (_) {
      return (deletedCount: 0, freedBytes: 0);
    }
  }

  Future<void> openAllFilesSettings() async {
    try {
      await _deviceChannel.invokeMethod('openSystemPanel', {
        'panel': 'all_files',
      });
    } catch (_) {}
  }

  Future<void> shareItem(SocialVaultItem item) async {
    String mime = '*/*';
    if (item.isGif) mime = item.ext == 'gif' ? 'image/gif' : 'video/*';
    if (item.isImage || item.isSticker) mime = 'image/*';
    if (item.isVideo) mime = 'video/*';
    if (item.isAudio) mime = 'audio/*';
    if (item.ext == 'pdf') mime = 'application/pdf';
    try {
      await _deviceChannel.invokeMethod('shareFile', {
        'path': item.vaultPath,
        'mime': mime,
        'subject': item.name,
      });
    } catch (_) {}
  }

  Future<void> openExternal(SocialVaultItem item) async {
    String mime = '*/*';
    if (item.isGif) mime = item.ext == 'gif' ? 'image/gif' : 'video/*';
    if (item.isImage || item.isSticker) mime = 'image/*';
    if (item.isVideo) mime = 'video/*';
    if (item.isAudio) mime = 'audio/*';
    if (item.ext == 'pdf') mime = 'application/pdf';
    try {
      await _deviceChannel.invokeMethod('openWithSystemApp', {
        'path': item.vaultPath,
        'mime': mime,
      });
    } catch (_) {}
  }

  Future<({int deletedCount, int freedBytes})> deleteItems(
    List<String> ids,
  ) async {
    if (ids.isEmpty) return (deletedCount: 0, freedBytes: 0);
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'deleteVaultItems',
        {'ids': ids},
      );
      final count = (res?['deletedCount'] as num?)?.toInt() ?? 0;
      final freed = (res?['freedBytes'] as num?)?.toInt() ?? 0;
      await loadItems();
      return (deletedCount: count, freedBytes: freed);
    } catch (_) {
      return (deletedCount: 0, freedBytes: 0);
    }
  }

  Future<int> clearDeletedSkipList() async {
    try {
      final count = await _channel.invokeMethod<int>('clearTombstones') ?? 0;
      _tombstoneCount = 0;
      notifyListeners();
      return count;
    } catch (_) {
      return 0;
    }
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  static String formatDateTime(int ms) {
    if (ms <= 0) return 'Never';
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final now = DateTime.now();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return 'Today, $hh:$mm';
    }
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} $hh:$mm';
  }
}

