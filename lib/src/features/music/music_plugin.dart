import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/controllers/story_editor_controller.dart';
import '../../core/models/editor_layer.dart';
import '../../core/utils/layer_utils.dart';
import '../../media/media_providers.dart';
import '../../plugins/editor_plugin.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';
import 'music_layer.dart';
import 'music_manager.dart';

class MusicPlugin extends EditorPlugin {
  const MusicPlugin()
      : super(id: 'music', name: 'Music', icon: LucideIcons.music);

  @override
  Set<LayerType> get supportedLayerTypes => const {LayerType.music};

  @override
  Set<String> get supportedWidgetTypes => const {'music', 'song'};

  @override
  EditorLayer createLayer() {
    return MusicLayer(
      id: '',
      url: '',
      title: 'Music',
      thumbnail: '',
      subtitle: '',
    );
  }

  @override
  Widget buildLayer(BuildContext context, EditorLayer layer) {
    final music = layer as MusicLayer;
    return LiquidGlassSurface(
      tier: GlassTier.regular,
      borderRadius: StoryDesignTokens.radiusCard,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _MusicArtwork(thumbnail: music.thumbnail),
          const SizedBox(width: 10),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                music.title.isEmpty ? 'Music' : music.title,
                style: StoryDesignTokens.uiStyle(13, weight: FontWeight.w600),
              ),
              if (music.subtitle.isNotEmpty)
                Text(
                  music.subtitle,
                  style: StoryDesignTokens.uiStyle(
                    11,
                    color: StoryDesignTokens.inkSecondary,
                    weight: FontWeight.w400,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          const _AzureWaveform(),
        ],
      ),
    );
  }

  @override
  Map<String, dynamic> toJson(EditorLayer layer) => (layer as MusicLayer).toJson();

  @override
  EditorLayer fromJson(Map<String, dynamic> json) => MusicLayer.fromJson(json);

  @override
  Future<void> onTap(
    BuildContext context,
    StoryEditorController controller,
  ) async {
    final provider = MediaProviderRegistry.instance.musicProviders.firstOrNull ??
        const LocalMusicProvider();
    final nav = Navigator.of(context);
    controller.setOverlayActive(true);
    try {
      final selectedTrack = await showModalBottomSheet<MusicTrack>(
        context: context,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.42),
        isScrollControlled: true,
        builder: (_) => _MusicPickerSheet(provider: provider),
      );
      if (selectedTrack == null || !nav.mounted) return;
      await nav.push(
        PageRouteBuilder(
          opaque: false,
          transitionDuration: StoryDesignTokens.motionStandard,
          pageBuilder: (_, _, _) => MusicTrimOverlay(
            track: selectedTrack,
            onCancel: () => nav.maybePop(),
            onConfirm: (startMs, durationMs) {
              controller.addLayer(
                MusicLayer(
                  id: LayerUtils.generateUniqueId('music'),
                  url: selectedTrack.audioUrl,
                  title: selectedTrack.title,
                  subtitle: selectedTrack.artist,
                  thumbnail: selectedTrack.albumArt,
                  startMs: startMs,
                  durationMs: durationMs,
                ),
              );
              nav.maybePop();
            },
          ),
          transitionsBuilder: (_, anim, _, child) => FadeTransition(
            opacity: CurvedAnimation(parent: anim, curve: StoryDesignTokens.curveStandard),
            child: child,
          ),
        ),
      );
    } finally {
      controller.setOverlayActive(false);
    }
  }
}

/// Music Picker Sheet matching Penpot board `07 · Music Picker Sheet`.
class _MusicPickerSheet extends StatefulWidget {
  final MusicProvider provider;

  const _MusicPickerSheet({required this.provider});

  @override
  State<_MusicPickerSheet> createState() => _MusicPickerSheetState();
}

class _MusicPickerSheetState extends State<_MusicPickerSheet> {
  final TextEditingController _search = TextEditingController();
  final Set<String> _savedIds = {};
  List<MusicTrack> _tracks = const [];
  bool _loading = true;
  String? _error;
  int _tab = 0; // 0 For you, 1 Trending, 2 Saved, 3 Original
  String? _selectedId;

  static const _tabs = ['For you', 'Trending', 'Saved', 'Original'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load([String query = '']) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = query.trim().isEmpty
          ? await widget.provider.trending(limit: 20)
          : await widget.provider.search(query.trim(), limit: 20);
      if (!mounted) return;
      setState(() {
        _tracks = page.data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load tracks: $e';
        _loading = false;
      });
    }
  }

  String _formatDuration(Duration d) {
    final total = d.inSeconds;
    final mins = total ~/ 60;
    final secs = (total % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  void _selectTrack(MusicTrack track) {
    Navigator.of(context).pop(track);
  }

  @override
  Widget build(BuildContext context) {
    final visibleTracks = switch (_tab) {
      2 => _tracks.where((t) => _savedIds.contains(t.id)).toList(),
      _ => _tracks,
    };

    return FractionallySizedBox(
      heightFactor: 0.78,
      child: StoryModalSheet(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Search input
              LiquidGlassSurface(
                tier: GlassTier.thin,
                borderRadius: StoryDesignTokens.radiusPill,
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.search,
                      size: 17,
                      color: StoryDesignTokens.inkSecondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _search,
                        textInputAction: TextInputAction.search,
                        onSubmitted: _load,
                        style: StoryDesignTokens.uiStyle(14, weight: FontWeight.w400),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          isCollapsed: true,
                          hintText: 'Search songs, artists, moods',
                          hintStyle: StoryDesignTokens.uiStyle(
                            14,
                            color: StoryDesignTokens.inkMuted,
                            weight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Segmented glass pill tabs (Penpot board 07)
              LiquidGlassSurface(
                tier: GlassTier.thin,
                borderRadius: StoryDesignTokens.radiusPill,
                height: 40,
                padding: const EdgeInsets.all(4),
                useBlur: false,
                child: Row(
                  children: List.generate(_tabs.length, (i) {
                    final active = _tab == i;
                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _tab = i);
                        },
                        child: AnimatedContainer(
                          duration: StoryDesignTokens.motionStandard,
                          curve: StoryDesignTokens.curveSheet,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: active
                                ? StoryDesignTokens.glassColor(GlassTier.light)
                                : null,
                            borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                          ),
                          child: Text(
                            _tabs[i],
                            maxLines: 1,
                            style: StoryDesignTokens.uiStyle(
                              12.5,
                              color: active
                                  ? StoryDesignTokens.inkInverse
                                  : StoryDesignTokens.inkSecondary,
                              weight: active ? FontWeight.w600 : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 14),

              // Track list
              Expanded(
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(color: StoryDesignTokens.azure),
                      )
                    : _error != null
                        ? Center(
                            child: Text(
                              _error!,
                              style: StoryDesignTokens.uiStyle(
                                12.5,
                                color: StoryDesignTokens.danger,
                              ),
                            ),
                          )
                        : visibleTracks.isEmpty
                            ? Center(
                                child: Text(
                                  _tab == 2 ? 'No saved tracks yet.' : 'No tracks found.',
                                  style: StoryDesignTokens.uiStyle(
                                    13,
                                    color: StoryDesignTokens.inkMuted,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: visibleTracks.length,
                                separatorBuilder: (_, _) => const SizedBox(height: 6),
                                itemBuilder: (_, idx) {
                                  final t = visibleTracks[idx];
                                  final selected = _selectedId == t.id;
                                  final saved = _savedIds.contains(t.id);
                                  return GestureDetector(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _selectedId = t.id);
                                      _selectTrack(t);
                                    },
                                    child: LiquidGlassSurface(
                                      tier: selected ? GlassTier.thin : GlassTier.regular,
                                      borderRadius: 18,
                                      overrideColor: selected ? null : Colors.transparent,
                                      overrideBorderColor: selected
                                          ? Colors.white.withValues(alpha: 0.22)
                                          : Colors.transparent,
                                      useBlur: false,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      ),
                                      child: Row(
                                        children: [
                                          _MusicArtwork(thumbnail: t.albumArt, size: 46),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  t.title,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: StoryDesignTokens.uiStyle(
                                                    14.5,
                                                    weight: FontWeight.w600,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${t.artist}  ·  ${_formatDuration(t.duration)}',
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: StoryDesignTokens.uiStyle(
                                                    12.5,
                                                    color: StoryDesignTokens.inkSecondary,
                                                    weight: FontWeight.w400,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: saved ? 'Remove bookmark' : 'Save track',
                                            onPressed: () {
                                              HapticFeedback.selectionClick();
                                              setState(() {
                                                if (!saved) {
                                                  _savedIds.add(t.id);
                                                } else {
                                                  _savedIds.remove(t.id);
                                                }
                                              });
                                            },
                                            icon: Icon(
                                              LucideIcons.bookmark,
                                              size: 19,
                                              color: saved
                                                  ? StoryDesignTokens.azureGlow
                                                  : StoryDesignTokens.inkSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Music Trim & Waveform overlay matching Penpot board `08 · Music Trim & Waveform`.
class MusicTrimOverlay extends StatefulWidget {
  final MusicTrack track;
  final VoidCallback onCancel;
  final void Function(int startMs, int durationMs) onConfirm;

  const MusicTrimOverlay({
    super.key,
    required this.track,
    required this.onCancel,
    required this.onConfirm,
  });

  @override
  State<MusicTrimOverlay> createState() => _MusicTrimOverlayState();
}

class _MusicTrimOverlayState extends State<MusicTrimOverlay> {
  static const List<double> _bars = [
    10, 18, 28, 14, 22, 34, 20, 12, 26, 36, 18, 12,
    30, 44, 24, 38, 16, 40, 28, 22, 42, 30, 16, 34,
    24, 14, 26, 18, 12, 24, 16, 10, 20, 14, 12, 18,
  ];

  static const List<Color?> _cardTints = [
    null,
    StoryDesignTokens.azure,
    StoryDesignTokens.trimPink,
    StoryDesignTokens.amber,
    StoryDesignTokens.friends,
    Color(0xFFBF5AF2),
  ];

  int _styleIndex = 0;
  int _tintIndex = 0;
  int _clipSeconds = 30;
  double _startFraction = 0.25;
  bool _playing = true;
  AudioPlayer? _player;
  Timer? _clipDebounce;

  int get _totalMs => widget.track.duration.inMilliseconds > 0
      ? widget.track.duration.inMilliseconds
      : 90000;

  int get _clipMs => math.min(_clipSeconds * 1000, _totalMs);

  int get _startMs =>
      (_totalMs * _startFraction).round().clamp(0, _totalMs - _clipMs);

  @override
  void initState() {
    super.initState();
    _initAudio();
  }

  Future<void> _initAudio() async {
    final url = widget.track.audioUrl.trim();
    if (url.isEmpty) return;
    try {
      final player = AudioPlayer();
      _player = player;
      await player.setUrl(url);
      if (!mounted) {
        await player.dispose();
        return;
      }
      await player.setClip(
        start: Duration(milliseconds: _startMs),
        end: Duration(milliseconds: _startMs + _clipMs),
      );
      await player.setLoopMode(LoopMode.one);
      if (_playing && mounted) {
        unawaited(player.play());
      }
    } catch (e) {
      debugPrint('MusicTrimOverlay audio preview unavailable: $e');
    }
  }

  void _scheduleClipUpdate() {
    if (_player == null) return;
    _clipDebounce?.cancel();
    _clipDebounce = Timer(const Duration(milliseconds: 180), () async {
      final player = _player;
      if (player == null || !mounted) return;
      try {
        await player.setClip(
          start: Duration(milliseconds: _startMs),
          end: Duration(milliseconds: _startMs + _clipMs),
        );
        await player.seek(Duration.zero);
        if (_playing && mounted) {
          unawaited(player.play());
        }
      } catch (e) {
        debugPrint('MusicTrimOverlay clip seek failed: $e');
      }
    });
  }

  void _togglePlayback() {
    HapticFeedback.selectionClick();
    final next = !_playing;
    setState(() => _playing = next);
    final player = _player;
    if (player == null) return;
    if (next) {
      unawaited(player.play());
    } else {
      unawaited(player.pause());
    }
  }

  @override
  void dispose() {
    _clipDebounce?.cancel();
    final player = _player;
    _player = null;
    if (player != null) {
      unawaited(player.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clipMs = _clipMs;
    final startMs = _startMs;
    final tint = _cardTints[_tintIndex];

    return Scaffold(
      backgroundColor: StoryDesignTokens.voidBlack.withValues(alpha: 0.62),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: Column(
            children: [
              // Top bar: Cancel · Album Art + Color wheel · Azure Done
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GlassPillButton(
                    label: 'Cancel',
                    tier: GlassTier.thin,
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    onPressed: widget.onCancel,
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _MusicArtwork(thumbnail: widget.track.albumArt, size: 42),
                      const SizedBox(width: 10),
                      Tooltip(
                        message: 'Card tint',
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _tintIndex = (_tintIndex + 1) % _cardTints.length);
                          },
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const SweepGradient(
                                colors: [
                                  Color(0xFFFF375F),
                                  Color(0xFFFFD60A),
                                  Color(0xFF30D158),
                                  Color(0xFF0A84FF),
                                  Color(0xFFFF375F),
                                ],
                              ),
                              border: Border.all(
                                color: tint ?? Colors.white,
                                width: tint != null ? 2.5 : 2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  GlassCircleButton(
                    icon: LucideIcons.check,
                    tooltip: 'Done',
                    tier: GlassTier.azure,
                    size: 44,
                    iconSize: 21,
                    onPressed: () => widget.onConfirm(startMs, clipMs),
                  ),
                ],
              ),

              // Center floating glass preview card (tints live when color wheel tapped)
              Expanded(
                child: Center(
                  child: LiquidGlassSurface(
                    tier: GlassTier.thick,
                    borderRadius: 26,
                    overrideColor: tint?.withValues(alpha: 0.24),
                    overrideBorderColor: tint?.withValues(alpha: 0.72),
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _styleIndex == 0 ? 'Music only' : widget.track.title,
                          textAlign: TextAlign.center,
                          style: StoryDesignTokens.uiStyle(
                            21,
                            color: StoryDesignTokens.inkPrimary,
                            weight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _styleIndex == 0
                              ? "Lyrics aren't available for this track."
                              : widget.track.artist,
                          textAlign: TextAlign.center,
                          style: StoryDesignTokens.uiStyle(
                            12.5,
                            color: tint != null
                                ? Colors.white.withValues(alpha: 0.88)
                                : StoryDesignTokens.inkSecondary,
                            weight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Display style circle toggles
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final (i, icon) in [
                    (0, LucideIcons.ban),
                    (1, LucideIcons.video),
                    (2, LucideIcons.alignLeft),
                    (3, LucideIcons.disc3),
                  ]) ...[
                    if (i > 0) const SizedBox(width: 12),
                    GlassCircleButton(
                      icon: icon,
                      tier: _styleIndex == i ? GlassTier.light : GlassTier.regular,
                      size: 42,
                      iconSize: 18,
                      onPressed: () => setState(() => _styleIndex = i),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),

              // Progress scrubber with trimPink markers
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  activeTrackColor: StoryDesignTokens.trimPink,
                  inactiveTrackColor: Colors.white.withValues(alpha: 0.22),
                  thumbColor: Colors.white,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                ),
                child: Slider(
                  value: _startFraction,
                  min: 0.0,
                  max: 0.75,
                  onChanged: (v) {
                    setState(() => _startFraction = v);
                    _scheduleClipUpdate();
                  },
                ),
              ),
              const SizedBox(height: 6),

              // Duration badge (30s) + Play/Stop button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _clipSeconds = _clipSeconds == 30 ? 15 : 30);
                      _scheduleClipUpdate();
                    },
                    child: LiquidGlassSurface(
                      tier: GlassTier.thin,
                      borderRadius: StoryDesignTokens.radiusPill,
                      width: 44,
                      height: 44,
                      child: Center(
                        child: Text(
                          '$_clipSeconds',
                          style: StoryDesignTokens.monoStyle(
                            13,
                            color: StoryDesignTokens.inkPrimary,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  GlassCircleButton(
                    icon: _playing ? LucideIcons.square : LucideIcons.play,
                    tooltip: _playing ? 'Pause' : 'Play',
                    tier: GlassTier.light,
                    size: 44,
                    iconSize: 16,
                    onPressed: _togglePlayback,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Glowing Azure selection window over waveform scrubber (Penpot 08)
              SizedBox(
                height: 70,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Active glowing window
                    LiquidGlassSurface(
                      tier: GlassTier.azure,
                      borderRadius: 14,
                      width: 148,
                      height: 66,
                      useBlur: false,
                      child: const SizedBox.shrink(),
                    ),
                    GestureDetector(
                      onHorizontalDragUpdate: (d) {
                        setState(() {
                          _startFraction = (_startFraction - d.delta.dx / 320).clamp(0.0, 0.75);
                        });
                        _scheduleClipUpdate();
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(_bars.length, (i) {
                          final inside = i >= 11 && i <= 24;
                          final isPlayhead = i == 17;
                          return Container(
                            width: 3.5,
                            height: _bars[i],
                            margin: const EdgeInsets.symmetric(horizontal: 2.2),
                            decoration: BoxDecoration(
                              color: isPlayhead
                                  ? StoryDesignTokens.trimPink
                                  : Colors.white.withValues(alpha: inside ? 0.96 : 0.24),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AzureWaveform extends StatefulWidget {
  const _AzureWaveform();

  @override
  State<_AzureWaveform> createState() => _AzureWaveformState();
}

class _AzureWaveformState extends State<_AzureWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(5, (i) {
            final wave = 0.5 + 0.5 * math.sin((_anim.value * 2 * math.pi) + i * 1.1);
            final h = 6.0 + wave * 12.0;
            return Container(
              width: 2.5,
              height: h,
              margin: const EdgeInsets.symmetric(horizontal: 1.2),
              decoration: BoxDecoration(
                color: StoryDesignTokens.azureGlow.withValues(alpha: i == 2 ? 0.55 : 0.95),
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        );
      },
    );
  }
}

class _MusicArtwork extends StatelessWidget {
  final String thumbnail;
  final double size;

  const _MusicArtwork({required this.thumbnail, this.size = 36});

  @override
  Widget build(BuildContext context) {
    if (thumbnail.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Image.network(
          thumbnail,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _MusicIcon(size: size),
        ),
      );
    }
    return _MusicIcon(size: size);
  }
}

class _MusicIcon extends StatelessWidget {
  final double size;

  const _MusicIcon({this.size = 36});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF5C6275), Color(0xFF1F222C)],
          ),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(
          LucideIcons.music,
          color: StoryDesignTokens.inkPrimary,
          size: size * 0.46,
        ),
      ),
    );
  }
}
