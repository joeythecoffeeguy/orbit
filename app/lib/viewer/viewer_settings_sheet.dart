import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../ui/clean_surfaces.dart';
import '../ui/orbit_icons.dart';
import '../ui/tokens.dart';
import 'viewer_preferences.dart';

/// Bottom sheet for photo and video viewer choices. Every toggle is saved
/// immediately into the encrypted settings table.
///
/// Rendered in the Settings language: a quiet canvas, one grouped
/// [CleanGroupCard] of [CleanRow] toggles, and solid inset dividers.
class ViewerSettingsSheet extends StatefulWidget {
  const ViewerSettingsSheet({
    super.key,
    required this.initial,
    required this.onChanged,
  });

  final ViewerPreferences initial;
  final Future<bool> Function(ViewerPreferences preferences) onChanged;

  @override
  State<ViewerSettingsSheet> createState() => _ViewerSettingsSheetState();
}

class _ViewerSettingsSheetState extends State<ViewerSettingsSheet> {
  late ViewerPreferences _prefs = widget.initial;
  var _saving = false;

  Future<void> _apply(ViewerPreferences next) async {
    if (_saving) return;
    final previous = _prefs;
    setState(() {
      _prefs = next;
      _saving = true;
    });
    final saved = await widget.onChanged(next);
    if (!mounted) return;
    setState(() {
      if (!saved) _prefs = previous;
      _saving = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        key: const ValueKey('viewer-settings-sheet'),
        padding: const EdgeInsets.fromLTRB(
          OrbitSpacing.four,
          OrbitSpacing.one,
          OrbitSpacing.four,
          OrbitSpacing.four,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Text(
                l10n.viewerSettingsTitle,
                style: cleanTitleStyle(context),
              ),
            ),
            const SizedBox(height: OrbitSpacing.three),
            CleanGroupCard(
              children: [
                _ToggleRow(
                  rowKey: const ValueKey('viewer-settings-filmstrip'),
                  glyph: OrbitGlyph.library,
                  title: l10n.viewerFilmstripTitle,
                  body: l10n.viewerFilmstripBody,
                  value: _prefs.showFilmstrip,
                  onChanged: _saving
                      ? null
                      : (value) =>
                          _apply(_prefs.copyWith(showFilmstrip: value)),
                ),
                _ToggleRow(
                  rowKey: const ValueKey('viewer-settings-autoplay'),
                  glyph: OrbitGlyph.play,
                  title: l10n.viewerAutoplayTitle,
                  body: l10n.viewerAutoplayBody,
                  value: _prefs.autoPlayVideo,
                  onChanged: _saving
                      ? null
                      : (value) =>
                          _apply(_prefs.copyWith(autoPlayVideo: value)),
                ),
                _ToggleRow(
                  rowKey: const ValueKey('viewer-settings-loop'),
                  glyph: OrbitGlyph.loop,
                  title: l10n.viewerLoopTitle,
                  body: l10n.viewerLoopBody,
                  value: _prefs.loopVideo,
                  onChanged: _saving
                      ? null
                      : (value) => _apply(_prefs.copyWith(loopVideo: value)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.rowKey,
    required this.glyph,
    required this.title,
    required this.body,
    required this.value,
    required this.onChanged,
  });

  final Key rowKey;
  final OrbitGlyph glyph;
  final String title;
  final String body;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: CleanRow(
        key: rowKey,
        glyph: glyph,
        title: title,
        subtitle: body,
        showChevron: false,
        trailing: Switch(value: value, onChanged: onChanged),
      ),
    );
  }
}
