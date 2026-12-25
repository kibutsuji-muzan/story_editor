import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/controllers/story_editor_controller.dart';
import '../../core/models/editor_layer.dart';
import '../../core/utils/layer_utils.dart';
import '../../plugins/editor_plugin.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';
import '../../widgets/story_sticker_surface.dart';
import 'location_layer.dart';

/// Host-supplied current-location fetcher so core SDK stays free of native GPS plugins.
typedef CurrentLocationFetcher = Future<({String label, double latitude, double longitude})?>
    Function();

/// Plugin providing generic Location tag stickers (GPS or manual place label).
class LocationPlugin extends EditorPlugin {
  /// Optional global host fetcher (e.g. backed by `geolocator` in the integrating app).
  static CurrentLocationFetcher? currentLocationFetcher;

  const LocationPlugin()
      : super(id: 'location', name: 'Location', icon: LucideIcons.mapPin);

  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.location};

  @override
  Set<String> get supportedWidgetTypes => const {'location', 'place'};

  @override
  EditorLayer createLayer() => LocationLayer(
        id: LayerUtils.generateUniqueId('location'),
        label: 'Location',
      );

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) {
    final loc = layer as LocationLayer;
    final theme = switch (loc.style) {
      LocationPillStyle.light => StoryWidgetTheme.light,
      LocationPillStyle.amber => StoryWidgetTheme.accent,
      LocationPillStyle.darkGlass => StoryWidgetTheme.dark,
    };
    final palette = StoryWidgetPalette.of(theme);

    return StoryStickerCard(
      theme: theme,
      borderRadius: StoryDesignTokens.radiusPill,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: palette.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              LucideIcons.mapPin,
              size: 13,
              color: theme == StoryWidgetTheme.accent ? Colors.white : palette.accent,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              loc.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: StoryDesignTokens.uiStyle(
                14,
                color: palette.foreground,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Map<String, dynamic> toJson(EditorLayer layer) =>
      (layer as LocationLayer).toJson();

  @override
  EditorLayer fromJson(Map<String, dynamic> json) =>
      LocationLayer.fromJson(json);

  @override
  Future<void> onTap(
    BuildContext context,
    StoryEditorController controller,
  ) async {
    await showLocationPickerSheet(context, controller);
  }

  static Future<void> showLocationPickerSheet(
    BuildContext context,
    StoryEditorController controller,
  ) {
    return showStoryWidgetSheet(
      context,
      controller,
      (_) => _LocationPickerSheet(controller: controller),
    );
  }
}

class _LocationPickerSheet extends StatefulWidget {
  final StoryEditorController controller;
  const _LocationPickerSheet({required this.controller});

  @override
  State<_LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<_LocationPickerSheet> {
  final TextEditingController _labelCtrl = TextEditingController();
  StoryWidgetTheme _style = StoryWidgetTheme.dark;
  bool _loadingGps = false;
  String? _error;

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  LocationPillStyle get _pillStyle => switch (_style) {
        StoryWidgetTheme.light => LocationPillStyle.light,
        StoryWidgetTheme.accent => LocationPillStyle.amber,
        StoryWidgetTheme.dark => LocationPillStyle.darkGlass,
      };

  void _addPlace(String label, {double? lat, double? lon}) {
    final trimmed = label.trim();
    if (trimmed.isEmpty) return;
    HapticFeedback.selectionClick();
    widget.controller.addLayer(
      LocationLayer(
        id: LayerUtils.generateUniqueId('location'),
        label: trimmed,
        latitude: lat,
        longitude: lon,
        style: _pillStyle,
      ),
    );
    Navigator.of(context).pop();
  }

  Future<void> _useCurrentLocation() async {
    final fetcher = LocationPlugin.currentLocationFetcher;
    if (fetcher == null) {
      setState(() => _error = 'GPS fetcher not configured. Type a place below.');
      return;
    }
    setState(() {
      _loadingGps = true;
      _error = null;
    });
    try {
      final result = await fetcher();
      if (!mounted) return;
      if (result == null) {
        setState(() {
          _loadingGps = false;
          _error = 'Location permission denied or GPS unavailable.';
        });
        return;
      }
      _addPlace(result.label, lat: result.latitude, lon: result.longitude);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingGps = false;
        _error = 'Could not read location: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Location',
          style: StoryDesignTokens.uiStyle(17, weight: FontWeight.w600),
        ),
        const SizedBox(height: 14),
        GlassPillButton(
          label: _loadingGps ? 'Getting GPS…' : 'Use Current Location',
          icon: LucideIcons.navigation,
          primary: true,
          height: 44,
          onPressed: _loadingGps ? null : _useCurrentLocation,
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: StoryDesignTokens.uiStyle(
              12,
              color: StoryDesignTokens.danger,
              weight: FontWeight.w400,
            ),
          ),
        ],
        const SizedBox(height: 12),
        WidgetSheetInput(
          controller: _labelCtrl,
          hintText: 'City or place name',
          onSubmitted: _addPlace,
        ),
        const SizedBox(height: 12),
        WidgetStyleSelector(
          value: _style,
          onChanged: (s) => setState(() => _style = s),
        ),
        const SizedBox(height: 16),
        GlassPillButton(
          label: 'Add Location',
          height: 46,
          onPressed: () => _addPlace(_labelCtrl.text),
        ),
      ],
    );
  }
}
