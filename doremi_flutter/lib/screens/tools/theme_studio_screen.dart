import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/theme_manager.dart';
import '../../widgets/common_ui.dart';

class ThemeStudioScreen extends StatefulWidget {
  const ThemeStudioScreen({super.key});

  @override
  State<ThemeStudioScreen> createState() => _ThemeStudioScreenState();
}

class _ThemeStudioScreenState extends State<ThemeStudioScreen> {
  static const _deviceChannel =
      MethodChannel('com.doremi.doremi_flutter/device');

  final ThemeManager _mgr = ThemeManager();
  late final TextEditingController _nameCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: _mgr.appName);
    _mgr.addListener(_refresh);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _mgr.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _applyWidgetStyle(int idx) async {
    final style = ThemeManager.widgetStyles[idx];
    await _mgr.setWidgetStyleIndex(idx);
    try {
      await _deviceChannel.invokeMethod('setWidgetStyle', {
        'bgColor': style['bg'] as int,
        'accentColor': style['accent'] as int,
        'title': _mgr.appName,
      });
    } catch (_) {}
    if (mounted) {
      AppUi.showSnack(context, 'Home Widget style updated to "${style['name']}"!');
    }
  }

  Future<void> _applyLauncherPreset(Map<String, String> preset) async {
    final alias = preset['alias']!;
    final label = preset['label']!;
    final ok = await _deviceChannel.invokeMethod<bool>(
          'setLauncherPreset',
          {'alias': alias},
        ) ??
        false;
    await _mgr.setLauncherAlias(alias);
    await _mgr.setAppName(label);
    _nameCtrl.text = label;
    if (mounted) {
      AppUi.showSnack(
        context,
        ok
            ? 'Icon & Name changed to "$label"! Home Screen updates in a few seconds.'
            : 'Applied in-app branding.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Brand, Icon & Theme Studio')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          const Text('App Name & Phone Launcher Icon',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Custom In-App Title',
                            hintText: 'e.g. Royal Roy 36',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () {
                          _mgr.setAppName(_nameCtrl.text);
                          AppUi.showSnack(context, 'App Title Updated!');
                        },
                        child: const Text('Apply'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Change Phone Drawer Icon & Label:',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ThemeManager.launcherPresets.map((p) {
                      final active = _mgr.launcherAlias == p['alias'];
                      return ChoiceChip(
                        avatar: Icon(
                          active ? Icons.check_circle : Icons.apps,
                          size: 16,
                        ),
                        label: Text('${p['label']} (${p['desc']})'),
                        selected: active,
                        onSelected: (_) => _applyLauncherPreset(p),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Font Size: ${(_mgr.fontScale * 100).round()}%',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Slider(
                    value: _mgr.fontScale,
                    min: 0.85,
                    max: 1.30,
                    divisions: 9,
                    label: '${(_mgr.fontScale * 100).round()}%',
                    onChanged: _mgr.setFontScale,
                  ),
                  const SizedBox(height: 6),
                  const Text('Font Family',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: ThemeManager.fontFamilies
                        .map(
                          (f) => ChoiceChip(
                            label: Text(f),
                            selected: _mgr.fontFamily == f,
                            onSelected: (_) => _mgr.setFontFamily(f),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text('All Widgets UI & Home Widget Customizer',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Widget Corner Style (Cards, Inputs, Buttons, Dialogs)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Sharp (6px)'),
                        selected: _mgr.cardRadius <= 8,
                        onSelected: (_) => _mgr.setCardRadius(6.0),
                      ),
                      ChoiceChip(
                        label: const Text('Rounded (14px)'),
                        selected: _mgr.cardRadius > 8 && _mgr.cardRadius < 20,
                        onSelected: (_) => _mgr.setCardRadius(14.0),
                      ),
                      ChoiceChip(
                        label: const Text('Pill (24px)'),
                        selected: _mgr.cardRadius >= 20,
                        onSelected: (_) => _mgr.setCardRadius(24.0),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Home Dashboard Tools Layout',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        avatar: const Icon(Icons.grid_view, size: 16),
                        label: const Text('2-Column Grid'),
                        selected: !_mgr.useListLayout,
                        onSelected: (_) => _mgr.setUseListLayout(false),
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.view_list, size: 16),
                        label: const Text('Compact List'),
                        selected: _mgr.useListLayout,
                        onSelected: (_) => _mgr.setUseListLayout(true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Android Home Screen Widget Style',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: List.generate(ThemeManager.widgetStyles.length, (i) {
                      final ws = ThemeManager.widgetStyles[i];
                      final active = _mgr.widgetStyleIndex == i;
                      return ChoiceChip(
                        avatar: CircleAvatar(
                          radius: 8,
                          backgroundColor: Color(ws['accent'] as int),
                        ),
                        label: Text(ws['name'] as String),
                        selected: active,
                        onSelected: (_) => _applyWidgetStyle(i),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text('20 Curated Themes',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: ThemeManager.presets.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.0,
            ),
            itemBuilder: (context, idx) {
              final p = ThemeManager.presets[idx];
              final selected = _mgr.themeIndex == idx;
              return InkWell(
                borderRadius: BorderRadius.circular(_mgr.cardRadius),
                onTap: () => _mgr.setThemeIndex(idx),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(_mgr.cardRadius),
                    border: Border.all(
                      color: selected ? p.primary : Colors.white12,
                      width: selected ? 2.2 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${idx + 1}. ${p.name}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 12),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (selected)
                            Icon(Icons.check_circle, size: 16, color: p.primary),
                        ],
                      ),
                      Row(
                        children: [
                          _swatch(p.background),
                          _swatch(p.primary),
                          _swatch(p.secondary),
                          _swatch(p.accent),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _swatch(Color c) {
    return Container(
      width: 18,
      height: 18,
      margin: const EdgeInsets.only(right: 6),
      decoration: BoxDecoration(
        color: c,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white24),
      ),
    );
  }
}
