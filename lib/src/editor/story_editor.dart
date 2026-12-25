import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../addons/addon_manager.dart';
import '../camera/camera_controller.dart';
import '../core/controllers/story_editor_controller.dart';
import '../core/models/config.dart';
import '../core/models/editor_extensions.dart';
import '../media/gallery_service.dart';
import '../media/media_asset.dart';
import '../media/media_providers.dart';
import '../plugins/plugin_registry.dart';
import '../themes/story_design_tokens.dart';
import '../ui/camera/snapchat_camera_view.dart';
import '../ui/export/export_settings_sheet.dart';
import '../ui/preview/story_preview_screen.dart';
import '../ui/sheets/addons_sheet.dart';
import '../ui/sheets/assets_browser_sheet.dart';
import '../ui/sheets/filters_effects_sheet.dart';
import '../ui/sheets/layers_manager_sheet.dart';
import '../ui/timeline/video_timeline_screen.dart';
import '../widgets/hud_primitives.dart';
import '../widgets/trash_can.dart';
import '../features/text/text_editor_sheet.dart';
import '../core/services/dismissable_overlay.dart';
import 'editor_toolbar.dart';
import 'story_canvas.dart';

class StoryEditor extends StatefulWidget {
  final StoryEditorController controller;
  final StoryEditorConfig? config;
  final PluginRegistry? pluginRegistry;
  final CameraController? cameraController;
  final GalleryService? galleryService;
  final bool cameraFirst;
  final VoidCallback? onTapText;
  final VoidCallback? onTapStickers;
  @Deprecated('Unused; supply via plugins or StoryEditorBuilders.')
  final VoidCallback? onTapMusic;
  @Deprecated('Unused; supply via plugins or StoryEditorBuilders.')
  final VoidCallback? onTapProduct;
  @Deprecated('Unused; supply via plugins or StoryEditorBuilders.')
  final VoidCallback? onTapYourStory;
  @Deprecated('Unused; supply via plugins or StoryEditorBuilders.')
  final VoidCallback? onTapCloseFriends;
  final VoidCallback? onTapSend;
  final String yourStoryLabel;
  final String closeFriendsLabel;
  final bool isAudioMuted;
  final VoidCallback? onToggleAudio;
  final VoidCallback? onTapClose;

  const StoryEditor({
    super.key,
    required this.controller,
    this.config,
    this.pluginRegistry,
    this.cameraController,
    this.galleryService,
    this.cameraFirst = false,
    this.onTapText,
    this.onTapStickers,
    this.onTapMusic,
    this.onTapProduct,
    this.onTapYourStory,
    this.onTapCloseFriends,
    this.onTapSend,
    this.yourStoryLabel = 'Your story',
    this.closeFriendsLabel = 'Close Friends',
    this.isAudioMuted = false,
    this.onToggleAudio,
    this.onTapClose,
  });

  @override
  State<StoryEditor> createState() => _StoryEditorState();
}

class _StoryEditorState extends State<StoryEditor> {
  late bool _isCameraMode;
  late final CameraController _cameraController;
  bool _railExpanded = false;

  @override
  void initState() {
    super.initState();
    _applyConfig(widget.config);
    _isCameraMode =
        widget.cameraFirst && widget.controller.state.background == null;
    _cameraController = widget.cameraController ?? CameraController();
  }

  @override
  void didUpdateWidget(covariant StoryEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.config, oldWidget.config) && widget.config != null) {
      _applyConfig(widget.config);
    }
  }

  // Applied only on init/update so rebuilds never re-register media providers.
  void _applyConfig(StoryEditorConfig? config) {
    if (config == null) return;
    StoryEditorConfig.instance = config;
    final keys = config.mediaApiKeys;
    if (keys != null) {
      MediaProviderRegistry.instance.configureApiKeys(keys);
    }
  }

  void _onMediaCaptured(MediaAsset asset) {
    widget.controller.setBackground(asset.toMediaSource());
    setState(() => _isCameraMode = false);
  }

  void _openQuickText(BuildContext context, PluginRegistry activeRegistry) {
    if (widget.onTapText != null) {
      widget.onTapText!();
      return;
    }
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        transitionDuration: StoryDesignTokens.motionStandard,
        pageBuilder: (_, _, _) => StoryEditorOverlay(
          child: TextEditorSheet(
            controller: widget.controller,
            pluginRegistry: activeRegistry,
          ),
        ),
        transitionsBuilder: (_, anim, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: anim, curve: StoryDesignTokens.curveStandard),
          child: child,
        ),
      ),
    );
  }

  Future<void> _tapPlugin(BuildContext context, PluginRegistry registry, String id) async {
    setState(() => _railExpanded = false);
    await registry.handleTap(id, context, widget.controller);
  }

  void _openPreview(BuildContext context, StoryEditorConfig config) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StoryEditorConfigScope(
          config: config,
          child: StoryPreviewScreen(
            controller: widget.controller,
            pluginRegistry: widget.pluginRegistry,
            builders: config.builders,
            exporter: config.exporter,
            activeFilterId: widget.controller.activeFilterId,
            activeEffectId: widget.controller.activeEffectId,
          ),
        ),
      ),
    );
  }

  void _openExportSheet(BuildContext ctx, StoryEditorConfig config) {
    Future<void> handleExport(StoryExportOptions opts) async {
      final exporter = config.exporter;
      if (exporter != null) {
        final result = await exporter.exportStory(
          controller: widget.controller,
          options: opts,
          filterId: widget.controller.activeFilterId,
          effectId: widget.controller.activeEffectId,
        );
        if (!ctx.mounted) return;
        ScaffoldMessenger.of(ctx).showSnackBar(
          SnackBar(
            content: Text(
              result.success
                  ? 'Exported: ${result.outputPath ?? opts.format}'
                  : (result.errorMessage ?? 'Export failed'),
            ),
          ),
        );
        return;
      }
      if (opts.exportAsProjectOnly && ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(
          const SnackBar(content: Text('Project JSON ready to save')),
        );
      }
    }

    final customSheet = config.builders?.exportSheetBuilder;
    if (customSheet != null) {
      showModalBottomSheet(
        context: ctx,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetCtx) => customSheet(sheetCtx, handleExport),
      );
      return;
    }
    ExportSettingsSheet.show(ctx, onExport: handleExport);
  }

  void _openTimeline(BuildContext ctx, StoryEditorConfig config) {
    setState(() => _railExpanded = false);
    final builders = config.builders;
    Navigator.of(ctx).push(
      MaterialPageRoute(
        builder: (_) => StoryEditorConfigScope(
          config: config,
          child: builders?.timelineBuilder?.call(ctx, widget.controller) ??
              VideoTimelineScreen(
                controller: widget.controller,
                pluginRegistry: widget.pluginRegistry,
                onExport: () => _openExportSheet(ctx, config),
              ),
        ),
      ),
    );
  }

  void _toggleRail() {
    HapticFeedback.selectionClick();
    setState(() => _railExpanded = !_railExpanded);
  }

  @override
  Widget build(BuildContext context) {
    StoryDesignTokens.syncFromContext(context);
    final activeRegistry = widget.pluginRegistry ?? PluginRegistry.instance;
    final config = widget.config ?? StoryEditorConfig.of(context);
    final builders = config.builders;
    final themeData = StoryThemeData.of(context);

    return StoryEditorConfigScope(
      config: config,
      child: DefaultTextStyle.merge(
      style: TextStyle(
        fontFamily: StoryDesignTokens.resolvedFontFamily,
        package: StoryDesignTokens.resolvedFontPackage,
      ),
      child: AnimatedSwitcher(
      duration: StoryDesignTokens.motionEmphasis,
      switchInCurve: StoryDesignTokens.curveStandard,
      switchOutCurve: StoryDesignTokens.curveStandard,
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.985, end: 1.0).animate(anim),
          child: child,
        ),
      ),
      child: _isCameraMode
          ? SnapchatCameraView(
              key: const ValueKey('camera_mode'),
              controller: _cameraController,
              onMediaCaptured: _onMediaCaptured,
              galleryService: widget.galleryService,
              onLensSelected: widget.controller.setFilter,
              onClose: widget.onTapClose,
            )
          : StoryEditorScope(
              key: const ValueKey('editor_mode'),
              notifier: widget.controller,
              child: Scaffold(
                backgroundColor: StoryDesignTokens.voidBlack,
                body: ListenableBuilder(
                  listenable: Listenable.merge([
                    widget.controller.trashCan,
                    widget.controller,
                  ]),
                  builder: (ctx, _) {
                    final isOverlay = widget.controller.isOverlayActive;
                    final hideChrome = isOverlay;
                    final hideBottom = isOverlay || widget.controller.trashCan.isDragging;
                    final hasFilterOrEffect =
                        widget.controller.activeFilterId != null ||
                            widget.controller.activeEffectId != null;

                    final railItems = <_RailAction>[
                      if (config.enableText)
                        _RailAction(
                          icon: LucideIcons.type,
                          label: 'Text',
                          onTap: () {
                            setState(() => _railExpanded = false);
                            _openQuickText(context, activeRegistry);
                          },
                        ),
                      _RailAction(
                        icon: LucideIcons.sticker,
                        label: 'Widgets',
                        accent: themeData.primaryAccentGlow,
                        onTap: () {
                          setState(() => _railExpanded = false);
                          if (widget.onTapStickers != null) {
                            widget.onTapStickers!();
                          } else if (builders?.widgetsSheetBuilder != null) {
                            showModalBottomSheet(
                              context: ctx,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (sheetCtx) =>
                                  builders!.widgetsSheetBuilder!(
                                sheetCtx,
                                widget.controller,
                              ),
                            );
                          } else {
                            AssetsBrowserSheet.show(
                              ctx,
                              widget.controller,
                              pluginRegistry: activeRegistry,
                            );
                          }
                        },
                      ),
                      _RailAction(
                        icon: LucideIcons.penTool,
                        label: 'Draw',
                        onTap: () => _tapPlugin(ctx, activeRegistry, 'drawing'),
                      ),
                      _RailAction(
                        icon: LucideIcons.sparkles,
                        label: 'Filters & Effects',
                        active: hasFilterOrEffect,
                        onTap: () {
                          setState(() => _railExpanded = false);
                          FiltersEffectsSheet.show(ctx, widget.controller, initialTab: 0);
                        },
                      ),
                    ];

                    final extraRailItems = <_RailAction>[
                      _RailAction(
                        icon: LucideIcons.scan,
                        label: 'Safe Zones',
                        active: widget.controller.isSafeZonesVisible,
                        onTap: () {
                          setState(() => _railExpanded = false);
                          widget.controller.toggleSafeZones();
                        },
                      ),
                      _RailAction(
                        icon: LucideIcons.layers,
                        label: 'Layers',
                        onTap: () {
                          setState(() => _railExpanded = false);
                          LayersManagerSheet.show(
                            ctx,
                            widget.controller,
                            pluginRegistry: activeRegistry,
                          );
                        },
                      ),
                      _RailAction(
                        icon: LucideIcons.film,
                        label: 'Timeline',
                        onTap: () => _openTimeline(ctx, config),
                      ),
                      if (AddonManager.instance.allAddons.isNotEmpty)
                        _RailAction(
                          icon: LucideIcons.puzzle,
                          label: 'Addons',
                          onTap: () {
                            setState(() => _railExpanded = false);
                            AddonsSheet.show(ctx, widget.controller);
                          },
                        ),
                      _RailAction(
                        icon: LucideIcons.download,
                        label: 'Save',
                        onTap: () {
                          setState(() => _railExpanded = false);
                          _openPreview(ctx, config);
                        },
                      ),
                    ];

                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        // 1. Full-bleed Story Canvas with smooth sheet scale-depth (1.0 → 0.94)
                        AnimatedScale(
                          scale: isOverlay ? 0.94 : 1.0,
                          duration: StoryDesignTokens.motionEmphasis,
                          curve: StoryDesignTokens.curveSheet,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(isOverlay ? 32 : 0),
                            child: DecoratedBox(
                              decoration: const BoxDecoration(
                                color: StoryDesignTokens.obsidian,
                              ),
                              child: StoryCanvas(
                                pluginRegistry: activeRegistry,
                                onTapEmpty: () {
                                  if (_railExpanded) {
                                    setState(() => _railExpanded = false);
                                  } else {
                                    _openQuickText(context, activeRegistry);
                                  }
                                },
                              ),
                            ),
                          ),
                        ),

                        // 2. Dim scrim when rail is expanded
                        IgnorePointer(
                          ignoring: !_railExpanded,
                          child: AnimatedOpacity(
                            opacity: (_railExpanded && !hideChrome) ? 1.0 : 0.0,
                            duration: StoryDesignTokens.motionStandard,
                            curve: StoryDesignTokens.curveStandard,
                            child: GestureDetector(
                              onTap: () => setState(() => _railExpanded = false),
                              child: ColoredBox(
                                color: StoryDesignTokens.voidBlack.withValues(alpha: 0.56),
                              ),
                            ),
                          ),
                        ),

                        // 4. Safe-area HUD chrome (auto-hides during overlays or Trash drag)
                        SafeArea(
                          child: Stack(
                            children: [
                              // Top Left Back + Undo/Redo + Center Now Playing pill
                              Positioned(
                                top: 10,
                                left: 14,
                                right: 14,
                                child: IgnorePointer(
                                  ignoring: hideChrome,
                                  child: AnimatedOpacity(
                                    opacity: hideChrome ? 0.0 : 1.0,
                                    duration: StoryDesignTokens.motionMicro,
                                    child: EditorToolbar(
                                      pluginRegistry: activeRegistry,
                                      onTapText: () => _openQuickText(context, activeRegistry),
                                      onTapClose: () {
                                        if (widget.cameraFirst) {
                                          setState(() => _isCameraMode = true);
                                        } else if (widget.onTapClose != null) {
                                          widget.onTapClose!();
                                        } else {
                                          Navigator.of(context).maybePop();
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ),

                              // Signature Right-Edge Vertical Liquid Glass Rail (Penpot 01 & 02)
                              // Single persistent right-anchored column so icons never jump mid-transition.
                              Positioned(
                                top: 10,
                                right: 14,
                                bottom: 96,
                                child: IgnorePointer(
                                  ignoring: hideChrome,
                                  child: AnimatedOpacity(
                                    opacity: hideChrome ? 0.0 : 1.0,
                                    duration: StoryDesignTokens.motionMicro,
                                    child: Align(
                                      alignment: Alignment.topRight,
                                      child: SingleChildScrollView(
                                        child: builders?.railBuilder?.call(
                                              ctx,
                                              widget.controller,
                                              _toggleRail,
                                              _railExpanded,
                                            ) ??
                                            _VerticalGlassRail(
                                              primaryActions: railItems,
                                              extraActions: extraRailItems,
                                              expanded: _railExpanded,
                                              onToggle: _toggleRail,
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              // Bottom-right Azure send CTA
                              Positioned(
                                right: 16,
                                bottom: 16,
                                child: IgnorePointer(
                                  ignoring: hideBottom,
                                  child: AnimatedOpacity(
                                    opacity: hideBottom ? 0.0 : 1.0,
                                    duration: StoryDesignTokens.motionMicro,
                                    child: AnimatedSlide(
                                      offset: hideBottom ? const Offset(0, 0.35) : Offset.zero,
                                      duration: StoryDesignTokens.motionStandard,
                                      curve: StoryDesignTokens.curveSheet,
                                      child: builders?.bottomActionBuilder?.call(
                                            ctx,
                                            widget.controller,
                                            () => _openPreview(ctx, config),
                                          ) ??
                                          GlassCircleButton(
                                            icon: LucideIcons.chevronRight,
                                            tooltip: 'Preview & Export',
                                            tier: GlassTier.azure,
                                            size: 48,
                                            iconSize: 22,
                                            onPressed: widget.onTapSend ??
                                                () => _openPreview(ctx, config),
                                          ),
                                    ),
                                  ),
                                ),
                              ),

                              const TrashCan(),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
      ),
      ),
    );
  }
}

class _RailAction {
  final IconData icon;
  final String label;
  final bool active;
  final Color? accent;
  final VoidCallback onTap;

  const _RailAction({
    required this.icon,
    required this.label,
    this.active = false,
    this.accent,
    required this.onTap,
  });
}

/// Right-anchored vertical Liquid Glass rail that keeps every core icon
/// pinned at the exact same `(x, y)` coordinate across expand/collapse.
class _VerticalGlassRail extends StatelessWidget {
  final List<_RailAction> primaryActions;
  final List<_RailAction> extraActions;
  final bool expanded;
  final VoidCallback onToggle;

  const _VerticalGlassRail({
    required this.primaryActions,
    required this.extraActions,
    required this.expanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topRight,
      children: [
        // Collapsed frosted capsule backing fades out cleanly while expanding.
        Positioned(
          top: 0,
          right: 0,
          width: 50,
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: expanded ? 0.0 : 1.0,
              duration: StoryDesignTokens.motionStandard,
              curve: StoryDesignTokens.curveStandard,
              child: LiquidGlassSurface(
                tier: GlassTier.regular,
                borderRadius: 25,
                width: 50,
                height: (primaryActions.length * 48.0) + 46.0,
                showShadow: false,
                child: const SizedBox.shrink(),
              ),
            ),
          ),
        ),

        // Persistent right-aligned column of icon rows (zero horizontal drift).
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (int i = 0; i < primaryActions.length; i++)
                _RailItemRow(
                  action: primaryActions[i],
                  expanded: expanded,
                ),

              // Extra tools smoothly unfold below the primary 5 without shifting them.
              ClipRect(
                child: AnimatedSize(
                  duration: StoryDesignTokens.motionStandard,
                  curve: StoryDesignTokens.curveSheet,
                  alignment: Alignment.topRight,
                  child: expanded
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final action in extraActions)
                              _RailItemRow(action: action, expanded: true),
                          ],
                        )
                      : const SizedBox(width: 50, height: 0),
                ),
              ),

              // Stationary expand/collapse chevron rotating 180° in place.
              SizedBox(
                width: 50,
                height: 38,
                child: Center(
                  child: Tooltip(
                    message: expanded ? 'Collapse tools' : 'More tools',
                    child: Material(
                      color: expanded
                          ? StoryDesignTokens.glassColor(GlassTier.regular)
                          : Colors.transparent,
                      shape: CircleBorder(
                        side: expanded
                            ? BorderSide(color: Colors.white.withValues(alpha: 0.09))
                            : BorderSide.none,
                      ),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onToggle,
                        child: SizedBox(
                          width: expanded ? 38 : 44,
                          height: expanded ? 38 : 36,
                          child: AnimatedRotation(
                            turns: expanded ? 0.5 : 0.0,
                            duration: StoryDesignTokens.motionStandard,
                            curve: StoryDesignTokens.curveSheet,
                            child: const Icon(
                              LucideIcons.chevronDown,
                              size: 18,
                              color: StoryDesignTokens.inkSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RailItemRow extends StatelessWidget {
  final _RailAction action;
  final bool expanded;

  const _RailItemRow({
    required this.action,
    required this.expanded,
  });

  @override
  Widget build(BuildContext context) {
    final themeData = StoryThemeData.of(context);
    final iconColor = action.active
        ? themeData.primaryAccentGlow
        : (action.accent ?? themeData.inkPrimary);

    return SizedBox(
      height: 48,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IgnorePointer(
            ignoring: !expanded,
            child: AnimatedOpacity(
              opacity: expanded ? 1.0 : 0.0,
              duration: StoryDesignTokens.motionMicro,
              curve: StoryDesignTokens.curveStandard,
              child: AnimatedSlide(
                offset: expanded ? Offset.zero : const Offset(0.18, 0),
                duration: StoryDesignTokens.motionStandard,
                curve: StoryDesignTokens.curveSheet,
                child: GestureDetector(
                  onTap: expanded
                      ? () {
                          HapticFeedback.selectionClick();
                          action.onTap();
                        }
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 10, left: 8, top: 8, bottom: 8),
                    child: Text(
                      action.label,
                      style: StoryDesignTokens.uiStyle(
                        13.5,
                        color: action.active
                            ? StoryDesignTokens.azureGlow
                            : StoryDesignTokens.inkPrimary,
                        weight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 50,
            height: 48,
            child: Center(
              child: Tooltip(
                message: action.label,
                child: AnimatedContainer(
                  duration: StoryDesignTokens.motionStandard,
                  curve: StoryDesignTokens.curveStandard,
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: expanded
                        ? StoryDesignTokens.glassColor(
                            action.active ? GlassTier.azure : GlassTier.thin,
                          )
                        : null,
                    border: expanded
                        ? Border.all(
                            color: StoryDesignTokens.glassRimColor(
                              action.active ? GlassTier.azure : GlassTier.thin,
                            ),
                            width: 1,
                          )
                        : null,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        action.onTap();
                      },
                      child: Icon(
                        action.icon,
                        size: 20,
                        color: action.active && expanded
                            ? StoryDesignTokens.inkPrimary
                            : iconColor,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class StoryEditorScope extends InheritedNotifier<StoryEditorController> {
  const StoryEditorScope({
    super.key,
    required StoryEditorController super.notifier,
    required super.child,
  });

  static StoryEditorController of(BuildContext context, {bool listen = true}) {
    if (listen) {
      final scope =
          context.dependOnInheritedWidgetOfExactType<StoryEditorScope>();
      assert(scope != null, 'No StoryEditorScope found in context');
      return scope!.notifier!;
    } else {
      final element =
          context.getElementForInheritedWidgetOfExactType<StoryEditorScope>();
      assert(element != null, 'No StoryEditorScope found in context');
      return (element!.widget as StoryEditorScope).notifier!;
    }
  }
}
