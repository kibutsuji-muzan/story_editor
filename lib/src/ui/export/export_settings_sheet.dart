import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';

/// Export configuration returned to host apps (SDK never uploads automatically).
class StoryExportOptions {
  final String format; // MP4, MOV, PNG, JPG, WEBP
  final double quality;
  final bool preserveMetadata;
  final bool includeTransparency;
  final bool saveEditableProject;
  final bool exportAsProjectOnly;

  const StoryExportOptions({
    this.format = 'MP4',
    this.quality = 0.9,
    this.preserveMetadata = true,
    this.includeTransparency = false,
    this.saveEditableProject = true,
    this.exportAsProjectOnly = false,
  });
}

/// Export Settings Sheet matching Penpot board `G1 · Export Settings`.
class ExportSettingsSheet extends StatefulWidget {
  final ValueChanged<StoryExportOptions> onExport;

  const ExportSettingsSheet({super.key, required this.onExport});

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<StoryExportOptions> onExport,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ExportSettingsSheet(onExport: onExport),
    );
  }

  @override
  State<ExportSettingsSheet> createState() => _ExportSettingsSheetState();
}

class _ExportSettingsSheetState extends State<ExportSettingsSheet> {
  static const _formats = ['MP4', 'MOV', 'PNG', 'JPG', 'WEBP'];
  int _mode = 0; // 0 = Rendered Media, 1 = Editable Project
  String _format = 'MP4';
  double _quality = 0.9;
  bool _preserveMetadata = true;
  bool _transparency = false;
  bool _saveProject = true;

  @override
  Widget build(BuildContext context) {
    return StoryModalSheet(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('Export', style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600)),
              const Spacer(),
              Text(
                'LOCAL OUTPUT',
                style: StoryDesignTokens.monoStyle(10, color: StoryDesignTokens.inkMuted),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Rendered Media | Editable Project toggle
          Container(
            height: 38,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: StoryDesignTokens.graphite,
              borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
              border: StoryDesignTokens.hairlineBorder(0.08),
            ),
            child: Row(
              children: [
                _segTab('Rendered Media', 0),
                _segTab('Editable Project', 1),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (_mode == 0) ...[
            Text(
              'OUTPUT FORMAT',
              style: StoryDesignTokens.monoStyle(9.5, color: StoryDesignTokens.inkMuted),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final f in _formats)
                  GestureDetector(
                    onTap: () => setState(() => _format = f),
                    child: AnimatedContainer(
                      duration: StoryDesignTokens.motionMicro,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: _format == f ? Colors.white : StoryDesignTokens.graphite,
                        borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                      ),
                      child: Text(
                        f,
                        style: StoryDesignTokens.monoStyle(
                          11,
                          color: _format == f
                              ? StoryDesignTokens.obsidian
                              : StoryDesignTokens.inkSecondary,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'QUALITY',
                  style: StoryDesignTokens.monoStyle(9.5, color: StoryDesignTokens.inkMuted),
                ),
                Text(
                  '${(_quality * 100).round()}%',
                  style: StoryDesignTokens.monoStyle(
                    11,
                    color: StoryDesignTokens.azureGlow,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                activeTrackColor: StoryDesignTokens.azure,
                inactiveTrackColor: StoryDesignTokens.slate,
                thumbColor: Colors.white,
              ),
              child: Slider(
                value: _quality,
                min: 0.2,
                max: 1.0,
                onChanged: (v) => setState(() => _quality = v),
              ),
            ),
            _toggleRow('Preserve Metadata (EXIF)', _preserveMetadata,
                (v) => setState(() => _preserveMetadata = v)),
            _toggleRow('Include Transparency (PNG)', _transparency,
                (v) => setState(() => _transparency = v)),
            _toggleRow('Save Editable .story.json', _saveProject,
                (v) => setState(() => _saveProject = v)),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: StoryDesignTokens.graphite,
                borderRadius: BorderRadius.circular(20),
                border: StoryDesignTokens.hairlineBorder(0.08),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.save, color: StoryDesignTokens.azureGlow, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Saves editable layers, transforms, filters, audio, and metadata as .story.json.',
                      style: StoryDesignTokens.uiStyle(
                        12.5,
                        color: StoryDesignTokens.inkSecondary,
                        weight: FontWeight.w400,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          GlassPillButton(
            label: _mode == 0 ? 'Render & Save Locally' : 'Save Project JSON',
            primary: true,
            height: 48,
            onPressed: () {
              Navigator.pop(context);
              widget.onExport(
                StoryExportOptions(
                  format: _format,
                  quality: _quality,
                  preserveMetadata: _preserveMetadata,
                  includeTransparency: _transparency,
                  saveEditableProject: _saveProject,
                  exportAsProjectOnly: _mode == 1,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _segTab(String label, int idx) {
    final active = _mode == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _mode = idx),
        child: AnimatedContainer(
          duration: StoryDesignTokens.motionMicro,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? StoryDesignTokens.azure : Colors.transparent,
            borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
          ),
          child: Text(
            label,
            style: StoryDesignTokens.uiStyle(
              12,
              color: active ? StoryDesignTokens.inkPrimary : StoryDesignTokens.inkSecondary,
              weight: active ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _toggleRow(String label, bool val, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: StoryDesignTokens.uiStyle(13, weight: FontWeight.w500)),
          AmberToggle(value: val, onChanged: onChanged),
        ],
      ),
    );
  }
}
