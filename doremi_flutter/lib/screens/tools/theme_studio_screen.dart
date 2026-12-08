import 'package:flutter/material.dart';
import '../../theme/theme_manager.dart';

class ThemeStudioScreen extends StatefulWidget {
  const ThemeStudioScreen({super.key});

  @override
  State<ThemeStudioScreen> createState() => _ThemeStudioScreenState();
}

class _ThemeStudioScreenState extends State<ThemeStudioScreen> {
  final ThemeManager _mgr = ThemeManager();

  @override
  void initState() {
    super.initState();
    _mgr.addListener(_refresh);
  }

  @override
  void dispose() {
    _mgr.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Theme & Font Studio (20 Themes)')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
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
                borderRadius: BorderRadius.circular(14),
                onTap: () => _mgr.setThemeIndex(idx),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(14),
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
