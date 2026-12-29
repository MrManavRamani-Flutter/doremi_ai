import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/vault_trash_sheet.dart';

enum WaVaultCategory {
  useful('Useful'),
  all('All'),
  folders('Folders'),
  statuses('Statuses'),
  profilePics('Profile Pics'),
  stickers('Stickers'),
  thumbs('Thumbs'),
  shared('Shared'),
  images('Images'),
  videos('Videos'),
  audio('Audio / Voice'),
  documents('Documents'),
  backups('Backups'),
  removedFromWa('Removed from WA'),
  other('Other');

  final String label;
  const WaVaultCategory(this.label);
}

class VisitedFolderInfo {
  final String name;
  final String actualName;
  final bool exists;
  final bool visited;
  final int fileCount;
  final int totalBytes;
  final int lastVisitedMs;

  const VisitedFolderInfo({
    required this.name,
    required this.actualName,
    required this.exists,
    required this.visited,
    required this.fileCount,
    required this.totalBytes,
    required this.lastVisitedMs,
  });

  factory VisitedFolderInfo.fromMap(Map<String, dynamic> m) =>
      VisitedFolderInfo(
        name: m['name']?.toString() ?? '',
        actualName: m['actualName']?.toString() ?? m['name']?.toString() ?? '',
        exists: m['exists'] == true,
        visited: m['visited'] == true,
        fileCount: (m['fileCount'] as num?)?.toInt() ?? 0,
        totalBytes: (m['totalBytes'] as num?)?.toInt() ?? 0,
        lastVisitedMs: (m['lastVisitedMs'] as num?)?.toInt() ?? 0,
      );
}

class WhatsAppSourceInfo {
  final String id;
  final String label;
  final String path;
  final bool exists;
  final bool readable;

  const WhatsAppSourceInfo({
    required this.id,
    required this.label,
    required this.path,
    required this.exists,
    required this.readable,
  });

  factory WhatsAppSourceInfo.fromMap(Map<String, dynamic> m) =>
      WhatsAppSourceInfo(
        id: m['id']?.toString() ?? '',
        label: m['label']?.toString() ?? 'WhatsApp',
        path: m['path']?.toString() ?? '',
        exists: m['exists'] == true,
        readable: m['readable'] == true,
      );
}

class WhatsAppVaultItem {
  final String id;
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
  final bool isReplacedHistory;

  const WhatsAppVaultItem({
    required this.id,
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
    required this.isReplacedHistory,
  });

  factory WhatsAppVaultItem.fromMap(Map<String, dynamic> m) {
    final extVal = (m['ext']?.toString() ?? '').toLowerCase();
    final nameVal = m['name']?.toString() ?? '';
    return WhatsAppVaultItem(
      id: m['id']?.toString() ?? '',
      name: nameVal,
      originalName: m['originalName']?.toString() ?? nameVal,
      relativePath: m['relativePath']?.toString() ?? '',
      sourceRoot: m['sourceRoot']?.toString() ?? '',
      sourceLabel: m['sourceLabel']?.toString() ?? 'WhatsApp',
      vaultPath: m['vaultPath']?.toString() ?? '',
      ext: extVal,
      rawExt: (m['rawExt']?.toString() ?? extVal).toLowerCase(),
      detectedFromMagic: m['detectedFromMagic'] == true,
      size: (m['size'] as num?)?.toInt() ?? 0,
      sourceModifiedMs: (m['sourceModifiedMs'] as num?)?.toInt() ?? 0,
      savedAtMs: (m['savedAtMs'] as num?)?.toInt() ?? 0,
      sha256: m['sha256']?.toString() ?? '',
      sourceExists: m['sourceExists'] != false,
      isReplacedHistory: m['isReplacedHistory'] == true,
    );
  }

  static const Set<String> imageExts = {
    'jpg', 'jpeg', 'png', 'webp', 'gif', 'heic', 'heif', 'avif', 'bmp',
  };
  static const Set<String> videoExts = {
    'mp4', 'mkv', 'mov', 'avi', 'webm', '3gp', 'm4v', 'flv', 'ts', 'wmv',
  };
  static const Set<String> audioExts = {
    'mp3', 'wav', 'm4a', 'aac', 'ogg', 'flac', 'opus', 'wma', 'amr', 'mid',
  };
  static const Set<String> docExts = {
    'pdf', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 'txt', 'csv',
    'json', 'xml', 'html', 'md', 'zip', 'rar', '7z', 'apk', 'vcf', 'log',
  };

  /// Strictly mutual-exclusive: a video is NEVER treated as an image.
  bool get isVideo => videoExts.contains(ext);
  bool get isImage => !isVideo && imageExts.contains(ext);
  bool get isAudio => !isVideo && !isImage && audioExts.contains(ext);
  bool get isDocument => !isVideo && !isImage && !isAudio && docExts.contains(ext);

  /// True for full-quality viewable, playable, readable media & backups.
  /// Excludes low-res `.Thumbs`/`.StickerThumbs` and raw unreadable `.tmp` files.
  bool get isUseful =>
      !isInThumbs &&
      !isInStickerThumbs &&
      (isImage ||
          isVideo ||
          isAudio ||
          isDocument ||
          primaryCategory == WaVaultCategory.backups);

  bool get isInShared => relativePath.toLowerCase().startsWith('.shared/');
  bool get isInStickerThumbs =>
      relativePath.toLowerCase().startsWith('.stickerthumbs/');
  bool get isInThumbs => relativePath.toLowerCase().startsWith('.thumbs/');
  bool get isInBackups => relativePath.toLowerCase().startsWith('backups/');
  bool get isInMedia => relativePath.toLowerCase().startsWith('media/');

  /// Top-level folder name inside WhatsApp root (e.g. `.Shared`, `Media`).
  String get topFolder {
    final idx = relativePath.indexOf('/');
    if (idx <= 0) return '';
    return relativePath.substring(0, idx);
  }

  /// Relative parent folder inside the WhatsApp root (e.g. `Media/WhatsApp Stickers`).
  String get folderPath {
    final idx = relativePath.lastIndexOf('/');
    if (idx <= 0) return '';
    return relativePath.substring(0, idx);
  }

  /// Display folder name for the immediate parent.
  String get parentFolderName {
    final fp = folderPath;
    if (fp.isEmpty) return 'WhatsApp Root';
    final segs = fp.split('/');
    return segs.last;
  }

  /// Primary smart category for filtering tabs.
  WaVaultCategory get primaryCategory {
    final lower = relativePath.toLowerCase();
    if (lower.contains('/.statuses/') ||
        lower.startsWith('.statuses/') ||
        lower.contains('/statuses/')) {
      return WaVaultCategory.statuses;
    }
    if (lower.contains('profile photo') || lower.contains('profile picture')) {
      return WaVaultCategory.profilePics;
    }
    if (lower.contains('whatsapp stickers') ||
        lower.contains('/stickers/') ||
        lower.startsWith('stickers/')) {
      return WaVaultCategory.stickers;
    }
    if (lower.startsWith('.stickerthumbs/') ||
        lower.startsWith('.thumbs/') ||
        lower.contains('/.stickerthumbs/') ||
        lower.contains('/.thumbs/')) {
      return WaVaultCategory.thumbs;
    }
    if (lower.startsWith('.shared/') || lower.contains('/.shared/')) {
      return WaVaultCategory.shared;
    }
    if (lower.startsWith('backups/') ||
        lower.contains('/backups/') ||
        ext == 'bak') {
      return WaVaultCategory.backups;
    }
    if (isVideo) return WaVaultCategory.videos;
    if (isImage) return WaVaultCategory.images;
    if (isAudio) return WaVaultCategory.audio;
    if (isDocument) return WaVaultCategory.documents;
    return WaVaultCategory.other;
  }

  bool matchesCategory(WaVaultCategory cat) {
    switch (cat) {
      case WaVaultCategory.useful:
        return isUseful;
      case WaVaultCategory.all:
      case WaVaultCategory.folders:
        return true;
      case WaVaultCategory.removedFromWa:
        return !sourceExists;
      case WaVaultCategory.stickers:
        return primaryCategory == WaVaultCategory.stickers;
      case WaVaultCategory.thumbs:
        return isInThumbs || isInStickerThumbs;
      case WaVaultCategory.shared:
        return isInShared;
      case WaVaultCategory.images:
        return isImage && !isInShared && !isInThumbs && !isInStickerThumbs;
      case WaVaultCategory.videos:
        return isVideo && !isInShared && !isInThumbs && !isInStickerThumbs;
      case WaVaultCategory.audio:
        return isAudio && !isInShared;
      case WaVaultCategory.documents:
        return isDocument && !isInShared && !isInBackups;
      case WaVaultCategory.backups:
        return isInBackups || primaryCategory == WaVaultCategory.backups;
      default:
        return primaryCategory == cat;
    }
  }

  /// Effective sort timestamp (prefer original WhatsApp modified time if known).
  int get displayTimeMs => sourceModifiedMs > 0 ? sourceModifiedMs : savedAtMs;
}

class WhatsAppVaultService extends ChangeNotifier {
  static final WhatsAppVaultService _instance =
      WhatsAppVaultService._internal();
  factory WhatsAppVaultService() => _instance;
  WhatsAppVaultService._internal();

  static const _channel =
      MethodChannel('com.doremi.doremi_flutter/whatsapp_vault');
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');

  static const _prefAutoSync = 'wa_vault_auto_sync_v1';
  static const _prefIncludeLegacy = 'wa_vault_include_legacy_v1';
  static const _prefIncludeBusiness = 'wa_vault_include_business_v1';
  static const _prefLastSyncMs = 'wa_vault_last_sync_ms_v1';

  static const String primaryWhatsAppPath =
      '/storage/emulated/0/Android/media/com.whatsapp/WhatsApp';
  static const String legacyWhatsAppPath = '/storage/emulated/0/WhatsApp';
  static const String businessWhatsAppPath =
      '/storage/emulated/0/Android/media/com.whatsapp.w4b/WhatsApp Business';

  static const List<String> coreFolderNames = [
    '.Shared',
    '.StickerThumbs',
    '.Thumbs',
    'Backups',
    'Media',
  ];

  bool _initialized = false;
  bool _hasAllFiles = false;
  bool _isSyncing = false;
  bool _loadingItems = false;
  bool _autoSyncEnabled = true;
  bool _includeLegacy = false;
  bool _includeBusiness = false;

  String _vaultPath = '';
  String _currentFolder = '';
  String _lastError = '';
  int _lastSyncMs = 0;
  int _totalBytes = 0;
  int _removedFromWaCount = 0;
  int _tombstoneCount = 0;
  int _trashCount = 0;

  int _scanned = 0;
  int _copied = 0;
  int _skipped = 0;
  int _failed = 0;
  int _copiedBytes = 0;

  List<WhatsAppSourceInfo> _sources = [];
  List<WhatsAppVaultItem> _items = [];
  List<VisitedFolderInfo> _visitedFolders = [];
  Timer? _pollTimer;

  bool get initialized => _initialized;
  bool get hasAllFiles => _hasAllFiles;
  bool get isSyncing => _isSyncing;
  bool get loadingItems => _loadingItems;
  bool get autoSyncEnabled => _autoSyncEnabled;
  bool get includeLegacy => _includeLegacy;
  bool get includeBusiness => _includeBusiness;

  String get vaultPath => _vaultPath;
  String get currentFolder => _currentFolder;
  String get lastError => _lastError;
  int get lastSyncMs => _lastSyncMs;
  int get totalBytes => _totalBytes;
  int get removedFromWaCount => _removedFromWaCount;
  int get tombstoneCount => _tombstoneCount;
  int get trashCount => _trashCount;

  int get scanned => _scanned;
  int get copied => _copied;
  int get skipped => _skipped;
  int get failed => _failed;
  int get copiedBytes => _copiedBytes;

  List<WhatsAppSourceInfo> get sources => _sources;
  List<WhatsAppVaultItem> get items => _items;
  List<VisitedFolderInfo> get visitedFolders => _visitedFolders;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _autoSyncEnabled = prefs.getBool(_prefAutoSync) ?? true;
    _includeLegacy = prefs.getBool(_prefIncludeLegacy) ?? false;
    _includeBusiness = prefs.getBool(_prefIncludeBusiness) ?? false;
    _lastSyncMs = prefs.getInt(_prefLastSyncMs) ?? 0;
    _initialized = true;
    await refreshSourcesAndStatus();
    await loadItems();
  }

  Future<void> setAutoSyncEnabled(bool value) async {
    _autoSyncEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefAutoSync, value);
    notifyListeners();
  }

  Future<void> setIncludeLegacy(bool value) async {
    _includeLegacy = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefIncludeLegacy, value);
    notifyListeners();
  }

  Future<void> setIncludeBusiness(bool value) async {
    _includeBusiness = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefIncludeBusiness, value);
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
            .map((e) => WhatsAppSourceInfo.fromMap(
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
    _hasAllFiles = status['hasAllFiles'] == true;
    _vaultPath = status['vaultPath']?.toString() ?? _vaultPath;
    _totalBytes = (status['totalBytes'] as num?)?.toInt() ?? _totalBytes;
    _removedFromWaCount =
        (status['removedFromWaCount'] as num?)?.toInt() ?? _removedFromWaCount;
    _tombstoneCount =
        (status['tombstoneCount'] as num?)?.toInt() ?? _tombstoneCount;
    _trashCount = (status['trashCount'] as num?)?.toInt() ?? _trashCount;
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
    final rawVisited = status['visitedFolders'] as List<dynamic>?;
    if (rawVisited != null) {
      _visitedFolders = rawVisited
          .map((e) => VisitedFolderInfo.fromMap(
              Map<String, dynamic>.from(e as Map)))
          .toList();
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
        _removedFromWaCount =
            (res['removedFromWaCount'] as num?)?.toInt() ?? 0;
        _tombstoneCount = (res['tombstoneCount'] as num?)?.toInt() ?? 0;
        _trashCount = (res['trashCount'] as num?)?.toInt() ?? 0;
        final rawVisited = res['visitedFolders'] as List<dynamic>?;
        if (rawVisited != null) {
          _visitedFolders = rawVisited
              .map((e) => VisitedFolderInfo.fromMap(
                  Map<String, dynamic>.from(e as Map)))
              .toList();
        }
        final rawItems = (res['items'] as List<dynamic>?) ?? [];
        _items = rawItems
            .map((e) => WhatsAppVaultItem.fromMap(
                Map<String, dynamic>.from(e as Map)))
            .toList();
        _items.sort((a, b) => b.displayTimeMs.compareTo(a.displayTimeMs));
      }
    } on MissingPluginException {
      _items = [];
    } catch (_) {}
    _loadingItems = false;
    notifyListeners();
  }

  List<Map<String, String>> _buildSyncSources() {
    final list = <Map<String, String>>[];
    final primaryInfo = _sources.where((s) => s.id == 'primary').firstOrNull;
    final legacyInfo = _sources.where((s) => s.id == 'legacy').firstOrNull;
    final businessInfo = _sources.where((s) => s.id == 'business').firstOrNull;

    if (primaryInfo == null || primaryInfo.exists) {
      list.add({
        'path': primaryWhatsAppPath,
        'prefix': '',
        'label': 'WhatsApp',
      });
    } else if (legacyInfo != null && legacyInfo.exists) {
      // Automatic fallback if device uses legacy path only
      list.add({
        'path': legacyWhatsAppPath,
        'prefix': '',
        'label': 'WhatsApp (Legacy)',
      });
    }

    if (_includeLegacy &&
        legacyInfo != null &&
        legacyInfo.exists &&
        list.every((s) => s['path'] != legacyWhatsAppPath)) {
      list.add({
        'path': legacyWhatsAppPath,
        'prefix': 'WhatsApp_Legacy',
        'label': 'WhatsApp (Legacy)',
      });
    }

    if (_includeBusiness && businessInfo != null && businessInfo.exists) {
      list.add({
        'path': businessWhatsAppPath,
        'prefix': 'WhatsApp_Business',
        'label': 'WhatsApp Business',
      });
    }
    return list;
  }

  Future<bool> startSync() async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'startSync',
        {'sources': _buildSyncSources()},
      );
      if (res != null && res['started'] == true) {
        _isSyncing = true;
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
    _pollTimer = Timer.periodic(const Duration(milliseconds: 450), (_) async {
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
      if (!_autoSyncEnabled || !_hasAllFiles || _isSyncing) return;
      await startSync();
    } catch (_) {}
  }

  Future<void> openAllFilesSettings() async {
    try {
      await _deviceChannel.invokeMethod('openSystemPanel', {
        'panel': 'all_files',
      });
    } catch (_) {}
  }

  Future<void> shareItem(WhatsAppVaultItem item) async {
    String mime = '*/*';
    if (item.isImage) mime = 'image/*';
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

  Future<Uint8List?> getVideoThumbnail(String path) async {
    try {
      return await _deviceChannel.invokeMethod<Uint8List>(
        'getVideoThumbnail',
        {'path': path},
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> openExternal(WhatsAppVaultItem item) async {
    String mime = '*/*';
    if (item.isImage) mime = 'image/*';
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

  /// Explicitly deletes items from the app's vault and records tombstones
  /// so future auto-syncs will NOT re-import deleted items still in WhatsApp.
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
      final count =
          await _channel.invokeMethod<int>('clearTombstones') ?? 0;
      _tombstoneCount = 0;
      notifyListeners();
      return count;
    } catch (_) {
      return 0;
    }
  }

  Future<List<VaultTrashEntry>> listTrashItems() async {
    try {
      final raw = await _channel.invokeListMethod<dynamic>('listTrashItems');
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

  Future<({int deletedCount, int freedBytes})> emptyTrash(
      [List<String>? ids]) async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'emptyTrash',
        {'ids': ids},
      );
      final count = (res?['deletedCount'] as num?)?.toInt() ?? 0;
      final freed = (res?['freedBytes'] as num?)?.toInt() ?? 0;
      await refreshSourcesAndStatus();
      return (deletedCount: count, freedBytes: freed);
    } catch (_) {
      return (deletedCount: 0, freedBytes: 0);
    }
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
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
    final yest = now.subtract(const Duration(days: 1));
    if (dt.year == yest.year && dt.month == yest.month && dt.day == yest.day) {
      return 'Yesterday, $hh:$mm';
    }
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} $hh:$mm';
  }
}

