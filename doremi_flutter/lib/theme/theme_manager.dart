import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppThemePreset {
  final String id;
  final String name;
  final Color background;
  final Color surface;
  final Color primary;
  final Color secondary;
  final Color accent;

  const AppThemePreset({
    required this.id,
    required this.name,
    required this.background,
    required this.surface,
    required this.primary,
    required this.secondary,
    required this.accent,
  });
}

class ThemeManager extends ChangeNotifier {
  static final ThemeManager _instance = ThemeManager._internal();
  factory ThemeManager() => _instance;
  ThemeManager._internal();

  static const List<AppThemePreset> presets = [
    AppThemePreset(id: 'royal_gold', name: 'Royal Gold', background: Color(0xFF0E0B1A), surface: Color(0xFF19142E), primary: Color(0xFFF5C451), secondary: Color(0xFF38BDF8), accent: Color(0xFF10B981)),
    AppThemePreset(id: 'cyber_neon', name: 'Cyber Neon', background: Color(0xFF0B0D18), surface: Color(0xFF15182B), primary: Color(0xFFEC4899), secondary: Color(0xFF06B6D4), accent: Color(0xFF10B981)),
    AppThemePreset(id: 'obsidian_cyan', name: 'Obsidian Cyan', background: Color(0xFF080E14), surface: Color(0xFF111C26), primary: Color(0xFF06B6D4), secondary: Color(0xFF3B82F6), accent: Color(0xFF22C55E)),
    AppThemePreset(id: 'crimson_ember', name: 'Crimson Ember', background: Color(0xFF160A0C), surface: Color(0xFF261216), primary: Color(0xFFEF4444), secondary: Color(0xFFF97316), accent: Color(0xFFFACC15)),
    AppThemePreset(id: 'emerald_matrix', name: 'Emerald Matrix', background: Color(0xFF06120C), surface: Color(0xFF0E2118), primary: Color(0xFF10B981), secondary: Color(0xFF34D399), accent: Color(0xFFA3E635)),
    AppThemePreset(id: 'sunset_coral', name: 'Sunset Coral', background: Color(0xFF180E14), surface: Color(0xFF291722), primary: Color(0xFFFB7185), secondary: Color(0xFFFBBF24), accent: Color(0xFF38BDF8)),
    AppThemePreset(id: 'midnight_violet', name: 'Midnight Violet', background: Color(0xFF0F0B1E), surface: Color(0xFF1B1536), primary: Color(0xFFA855F7), secondary: Color(0xFFEC4899), accent: Color(0xFF2DD4BF)),
    AppThemePreset(id: 'oceanic_deep', name: 'Oceanic Deep', background: Color(0xFF07131E), surface: Color(0xFF0F2336), primary: Color(0xFF0EA5E9), secondary: Color(0xFF2DD4BF), accent: Color(0xFFF59E0B)),
    AppThemePreset(id: 'nordic_slate', name: 'Nordic Slate', background: Color(0xFF0F172A), surface: Color(0xFF1E293B), primary: Color(0xFF94A3B8), secondary: Color(0xFF38BDF8), accent: Color(0xFF34D399)),
    AppThemePreset(id: 'sakura_bloom', name: 'Sakura Bloom', background: Color(0xFF1A0D16), surface: Color(0xFF2B1725), primary: Color(0xFFF472B6), secondary: Color(0xFFC084FC), accent: Color(0xFF34D399)),
    AppThemePreset(id: 'solar_amber', name: 'Solar Amber', background: Color(0xFF141007), surface: Color(0xFF241D0E), primary: Color(0xFFF59E0B), secondary: Color(0xFFFDE047), accent: Color(0xFFFB7185)),
    AppThemePreset(id: 'toxic_lime', name: 'Toxic Lime', background: Color(0xFF0C1207), surface: Color(0xFF17210F), primary: Color(0xFF84CC16), secondary: Color(0xFF22D3EE), accent: Color(0xFFFACC15)),
    AppThemePreset(id: 'arctic_frost', name: 'Arctic Frost', background: Color(0xFF0A141A), surface: Color(0xFF13242E), primary: Color(0xFF67E8F9), secondary: Color(0xFFBAE6FD), accent: Color(0xFF6EE7B7)),
    AppThemePreset(id: 'velvet_rose', name: 'Velvet Rose', background: Color(0xFF170B12), surface: Color(0xFF281320), primary: Color(0xFFE11D48), secondary: Color(0xFFF43F5E), accent: Color(0xFFFBBF24)),
    AppThemePreset(id: 'coffee_mocha', name: 'Coffee Mocha', background: Color(0xFF140F0C), surface: Color(0xFF241B16), primary: Color(0xFFD97706), secondary: Color(0xFFF59E0B), accent: Color(0xFF10B981)),
    AppThemePreset(id: 'space_indigo', name: 'Space Indigo', background: Color(0xFF0B0C1D), surface: Color(0xFF161836), primary: Color(0xFF6366F1), secondary: Color(0xFF22D3EE), accent: Color(0xFFEC4899)),
    AppThemePreset(id: 'mint_breeze', name: 'Mint Breeze', background: Color(0xFF071412), surface: Color(0xFF0F2420), primary: Color(0xFF2DD4BF), secondary: Color(0xFF34D399), accent: Color(0xFF38BDF8)),
    AppThemePreset(id: 'electric_cobalt', name: 'Electric Cobalt', background: Color(0xFF080E1E), surface: Color(0xFF101C3A), primary: Color(0xFF3B82F6), secondary: Color(0xFF60A5FA), accent: Color(0xFFF59E0B)),
    AppThemePreset(id: 'bronze_titanium', name: 'Bronze Titanium', background: Color(0xFF12100E), surface: Color(0xFF201C18), primary: Color(0xFFFB923C), secondary: Color(0xFFFDBA74), accent: Color(0xFF38BDF8)),
    AppThemePreset(id: 'pure_mono', name: 'Pure Monochrome', background: Color(0xFF09090B), surface: Color(0xFF18181B), primary: Color(0xFFF4F4F5), secondary: Color(0xFFA1A1AA), accent: Color(0xFF22C55E)),
  ];

  static const List<String> fontFamilies = [
    'System',
    'sans-serif',
    'serif',
    'monospace',
    'sans-serif-condensed',
  ];

  static const List<Map<String, String>> launcherPresets = [
    {'alias': '.AliasRoyalPixel', 'label': 'RoyalPixel 36', 'desc': 'Gold Crown & Pixels'},
    {'alias': '.AliasRoyalRoy', 'label': 'Royal Roy 36', 'desc': 'Cyber Pink Ring'},
    {'alias': '.AliasDreamPixel', 'label': 'Dream Pixel', 'desc': 'Emerald Matrix Prism'},
    {'alias': '.AliasRoyalDream', 'label': 'RoyalDream OS', 'desc': 'Crimson Gold Star'},
    {'alias': '.AliasRoyPro', 'label': 'RoyPixel Pro', 'desc': 'Cobalt Shield'},
  ];

  static const List<Map<String, dynamic>> widgetStyles = [
    {'name': 'Obsidian', 'bg': 0xFF181826, 'accent': 0xFF10B981},
    {'name': 'Royal Gold', 'bg': 0xFF19142E, 'accent': 0xFFF5C451},
    {'name': 'Cyber Pink', 'bg': 0xFF15182B, 'accent': 0xFFEC4899},
    {'name': 'Ocean Cyan', 'bg': 0xFF0F2336, 'accent': 0xFF06B6D4},
    {'name': 'Emerald', 'bg': 0xFF0E2118, 'accent': 0xFF34D399},
  ];

  int _themeIndex = 0;
  double _fontScale = 1.0;
  String _fontFamily = 'System';
  String _appName = 'RoyalPixel 36';
  String _launcherAlias = '.AliasRoyalPixel';
  double _cardRadius = 14.0;
  bool _useListLayout = false;
  int _widgetStyleIndex = 0;
  int _mediaViewIndex = 3; // 0..6 for 7 UI View Formats

  int get themeIndex => _themeIndex;
  AppThemePreset get current => presets[_themeIndex.clamp(0, presets.length - 1)];
  double get fontScale => _fontScale;
  String get fontFamily => _fontFamily;
  String get appName => _appName;
  String get launcherAlias => _launcherAlias;
  double get cardRadius => _cardRadius;
  bool get useListLayout => _useListLayout;
  int get widgetStyleIndex => _widgetStyleIndex;
  int get mediaViewIndex => _mediaViewIndex;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _themeIndex = (prefs.getInt('theme_index') ?? 0).clamp(0, presets.length - 1);
    _fontScale = (prefs.getDouble('font_scale') ?? 1.0).clamp(0.85, 1.30);
    _fontFamily = prefs.getString('font_family') ?? 'System';
    _appName = prefs.getString('custom_app_name') ?? 'RoyalPixel 36';
    _launcherAlias = prefs.getString('launcher_alias') ?? '.AliasRoyalPixel';
    _cardRadius = (prefs.getDouble('card_radius') ?? 14.0).clamp(4.0, 26.0);
    _useListLayout = prefs.getBool('use_list_layout') ?? false;
    _widgetStyleIndex =
        (prefs.getInt('widget_style_index') ?? 0).clamp(0, widgetStyles.length - 1);
    _mediaViewIndex = (prefs.getInt('preferred_media_view_mode') ?? 3).clamp(0, 6);
    notifyListeners();
  }

  Future<void> setAppName(String name) async {
    _appName = name.trim().isEmpty ? 'RoyalPixel 36' : name.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('custom_app_name', _appName);
    notifyListeners();
  }

  Future<void> setLauncherAlias(String alias) async {
    _launcherAlias = alias;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('launcher_alias', _launcherAlias);
    notifyListeners();
  }

  Future<void> setThemeIndex(int index) async {
    _themeIndex = index.clamp(0, presets.length - 1);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('theme_index', _themeIndex);
    notifyListeners();
  }

  Future<void> setFontScale(double scale) async {
    _fontScale = scale.clamp(0.85, 1.30);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('font_scale', _fontScale);
    notifyListeners();
  }

  Future<void> setFontFamily(String family) async {
    _fontFamily = family;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('font_family', _fontFamily);
    notifyListeners();
  }

  Future<void> setCardRadius(double radius) async {
    _cardRadius = radius.clamp(4.0, 26.0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('card_radius', _cardRadius);
    notifyListeners();
  }

  Future<void> setUseListLayout(bool useList) async {
    _useListLayout = useList;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('use_list_layout', _useListLayout);
    notifyListeners();
  }

  Future<void> setWidgetStyleIndex(int idx) async {
    _widgetStyleIndex = idx.clamp(0, widgetStyles.length - 1);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('widget_style_index', _widgetStyleIndex);
    notifyListeners();
  }

  Future<void> setMediaViewIndex(int idx) async {
    _mediaViewIndex = idx.clamp(0, 6);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('preferred_media_view_mode', _mediaViewIndex);
    notifyListeners();
  }
}

