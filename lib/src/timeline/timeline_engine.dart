import 'dart:math' as math;

import '../core/controllers/story_editor_controller.dart';
import '../core/models/editor_layer.dart';
import '../core/models/media_source.dart';
import '../features/datetime/datetime_layer.dart';
import '../features/image/image_layer.dart';
import '../features/link/link_layer.dart';
import '../features/location/location_layer.dart';
import '../features/music/music_layer.dart';
import '../features/polls/polls_layer.dart';
import '../features/question/question_layer.dart';
import '../features/sticker/sticker_layer.dart';
import '../features/text/text_layer.dart';
import '../features/countdown/countdown_layer.dart';
import '../features/emoji_slider/emoji_slider_layer.dart';
import '../features/reaction/reaction_layer.dart';
import '../features/timer/timer_layer.dart';
import '../plugins/plugin_registry.dart';

enum TimelineTrackKind { overlay, video, audio }

enum TimelineClipSourceType { video, image, audio, overlay }

/// Immutable clip on a single timeline track row.
class TimelineClip {
  static const Duration minDuration = Duration(milliseconds: 300);
  static const double minSpeed = 0.25;
  static const double maxSpeed = 4.0;
  static const String videoSpineRowKey = 'video_spine';

  final String id;
  final TimelineTrackKind track;
  final TimelineClipSourceType sourceType;
  final String label;
  final String? sourcePath;
  final Duration sourceStart;
  final Duration sourceEnd;
  final Duration timelineStart;
  final double speed;
  final double volume;
  final bool muted;
  final int colorValue;
  final String? layerId;
  /// Row grouping key so distinct overlay/audio elements never overlap on the
  /// same row, while split halves of the same element stay on one row.
  final String rowKey;

  const TimelineClip({
    required this.id,
    required this.track,
    required this.sourceType,
    required this.label,
    required this.sourceStart,
    required this.sourceEnd,
    required this.timelineStart,
    this.sourcePath,
    this.speed = 1.0,
    this.volume = 1.0,
    this.muted = false,
    this.colorValue = 0xFF0A84FF,
    this.layerId,
    String? rowKey,
  }) : rowKey = rowKey ??
            (track == TimelineTrackKind.video ? videoSpineRowKey : id);

  /// Unscaled duration within the source asset.
  Duration get sourceDuration {
    final diff = sourceEnd - sourceStart;
    return diff.isNegative ? Duration.zero : diff;
  }

  /// Effective playback duration on the timeline after applying [speed].
  Duration get duration {
    final safeSpeed = speed.clamp(minSpeed, maxSpeed);
    final micros = (sourceDuration.inMicroseconds / safeSpeed).round();
    final clamped = math.max(minDuration.inMicroseconds, micros);
    return Duration(microseconds: clamped);
  }

  Duration get timelineEnd => timelineStart + duration;

  bool contains(Duration position) =>
      position >= timelineStart && position <= timelineEnd;

  /// Maps a timeline timestamp to the corresponding offset inside the source.
  Duration sourceTimeAt(Duration position) {
    final rel = position - timelineStart;
    if (rel <= Duration.zero) return sourceStart;
    final scaled = (rel.inMicroseconds * speed.clamp(minSpeed, maxSpeed)).round();
    final raw = sourceStart + Duration(microseconds: scaled);
    if (raw > sourceEnd) return sourceEnd;
    return raw;
  }

  TimelineClip copyWith({
    String? id,
    TimelineTrackKind? track,
    TimelineClipSourceType? sourceType,
    String? label,
    String? sourcePath,
    Duration? sourceStart,
    Duration? sourceEnd,
    Duration? timelineStart,
    double? speed,
    double? volume,
    bool? muted,
    int? colorValue,
    String? layerId,
    String? rowKey,
  }) {
    return TimelineClip(
      id: id ?? this.id,
      track: track ?? this.track,
      sourceType: sourceType ?? this.sourceType,
      label: label ?? this.label,
      sourcePath: sourcePath ?? this.sourcePath,
      sourceStart: sourceStart ?? this.sourceStart,
      sourceEnd: sourceEnd ?? this.sourceEnd,
      timelineStart: timelineStart ?? this.timelineStart,
      speed: speed ?? this.speed,
      volume: volume ?? this.volume,
      muted: muted ?? this.muted,
      colorValue: colorValue ?? this.colorValue,
      layerId: layerId ?? this.layerId,
      rowKey: rowKey ?? this.rowKey,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'track': track.name,
        'rowKey': rowKey,
        'sourceType': sourceType.name,
        'label': label,
        if (sourcePath != null) 'sourcePath': sourcePath,
        'sourceStartMs': sourceStart.inMilliseconds,
        'sourceEndMs': sourceEnd.inMilliseconds,
        'timelineStartMs': timelineStart.inMilliseconds,
        'speed': speed,
        'volume': volume,
        'muted': muted,
        'colorValue': colorValue,
        if (layerId != null) 'layerId': layerId,
      };
}

/// Per-track control flags.
class TimelineTrackState {
  final TimelineTrackKind kind;
  final bool locked;
  final bool muted;
  final bool hidden;

  const TimelineTrackState({
    required this.kind,
    this.locked = false,
    this.muted = false,
    this.hidden = false,
  });

  TimelineTrackState copyWith({
    bool? locked,
    bool? muted,
    bool? hidden,
  }) {
    return TimelineTrackState(
      kind: kind,
      locked: locked ?? this.locked,
      muted: muted ?? this.muted,
      hidden: hidden ?? this.hidden,
    );
  }
}

/// Ordered visual row derived from [TimelineEngine] so every overlay and
/// audio element gets its own non-overlapping horizontal lane.
class TimelineRow {
  final String key;
  final TimelineTrackKind kind;
  final String label;
  final List<TimelineClip> clips;
  final bool locked;
  final bool muted;
  final bool hidden;
  final int colorValue;

  const TimelineRow({
    required this.key,
    required this.kind,
    required this.label,
    required this.clips,
    required this.locked,
    required this.muted,
    required this.hidden,
    required this.colorValue,
  });

  bool containsClipId(String? id) =>
      id != null && clips.any((c) => c.id == id);
}

/// Immutable snapshot stored inside [TimelineEngine]'s undo/redo stacks.
class TimelineSnapshot {
  final List<TimelineClip> clips;
  final Map<TimelineTrackKind, TimelineTrackState> tracks;
  final Map<String, TimelineTrackState> rowOverrides;
  final String? selectedClipId;
  final Duration playhead;

  const TimelineSnapshot({
    required this.clips,
    required this.tracks,
    required this.rowOverrides,
    required this.selectedClipId,
    required this.playhead,
  });
}

/// Pure, deterministic multi-track timeline engine with undo/redo, gap-free
/// video packing, separate non-overlapping element rows, source-accurate
/// split/trim/speed math, and edge snapping.
class TimelineEngine {
  static const int maxHistory = 50;
  static const Duration minSplitPiece = Duration(milliseconds: 250);
  static const Duration snapThreshold = Duration(milliseconds: 180);

  List<TimelineClip> _clips;
  Map<TimelineTrackKind, TimelineTrackState> _tracks;
  Map<String, TimelineTrackState> _rowOverrides = {};
  String? _selectedClipId;
  Duration _playhead;
  final Duration _fallbackDuration;
  final List<TimelineSnapshot> _undoStack = [];
  final List<TimelineSnapshot> _redoStack = [];
  int _idSeq = 1;

  TimelineEngine({
    List<TimelineClip> initialClips = const [],
    Duration fallbackDuration = const Duration(seconds: 15),
  })  : _fallbackDuration = fallbackDuration > Duration.zero
            ? fallbackDuration
            : const Duration(seconds: 15),
        _tracks = {
          TimelineTrackKind.overlay:
              const TimelineTrackState(kind: TimelineTrackKind.overlay),
          TimelineTrackKind.video:
              const TimelineTrackState(kind: TimelineTrackKind.video),
          TimelineTrackKind.audio:
              const TimelineTrackState(kind: TimelineTrackKind.audio),
        },
        _clips = normalizeVideoTrack(initialClips),
        _playhead = Duration.zero {
    _idSeq = _clips.length + 1;
    final firstVideo =
        _clips.where((c) => c.track == TimelineTrackKind.video).firstOrNull;
    _selectedClipId = firstVideo?.id ?? _clips.firstOrNull?.id;
  }

  /// Builds a timeline seeded from real [StoryEditorController] state, or a
  /// clean default sequence when opened standalone without a controller.
  factory TimelineEngine.fromEditor({
    StoryEditorController? controller,
    PluginRegistry? pluginRegistry,
    Duration fallbackDuration = const Duration(seconds: 15),
  }) {
    final safeTotal = fallbackDuration > const Duration(seconds: 1)
        ? fallbackDuration
        : const Duration(seconds: 15);
    if (controller == null) {
      return TimelineEngine.sample(fallbackDuration: safeTotal);
    }

    final clips = <TimelineClip>[];
    final bg = controller.state.background;
    if (bg != null) {
      final path = switch (bg) {
        FileMediaSource f => f.file.path,
        NetworkMediaSource n => n.url,
        AssetMediaSource a => a.path,
        _ => null,
      };
      final label = path != null ? _basename(path) : (bg.type == MediaType.video ? 'Video clip' : 'Photo');
      clips.add(
        TimelineClip(
          id: 'vid_1',
          track: TimelineTrackKind.video,
          sourceType: bg.type == MediaType.video
              ? TimelineClipSourceType.video
              : TimelineClipSourceType.image,
          label: label,
          sourcePath: path,
          sourceStart: Duration.zero,
          sourceEnd: safeTotal,
          timelineStart: Duration.zero,
          colorValue: 0xFF0A84FF,
        ),
      );
    } else {
      clips.add(
        TimelineClip(
          id: 'vid_1',
          track: TimelineTrackKind.video,
          sourceType: TimelineClipSourceType.image,
          label: 'Canvas',
          sourceStart: Duration.zero,
          sourceEnd: safeTotal,
          timelineStart: Duration.zero,
          colorValue: 0xFF0A84FF,
        ),
      );
    }

    int ovIdx = 0;
    int auIdx = 0;
    for (final layer in controller.layers) {
      if (layer is MusicLayer) {
        auIdx++;
        clips.add(
          TimelineClip(
            id: 'aud_$auIdx',
            track: TimelineTrackKind.audio,
            sourceType: TimelineClipSourceType.audio,
            label: layer.title.isNotEmpty ? layer.title : 'Audio $auIdx',
            sourcePath: layer.url.isNotEmpty ? layer.url : null,
            sourceStart: Duration(milliseconds: layer.startMs),
            sourceEnd: Duration(
              milliseconds: layer.startMs +
                  math.min(
                    layer.durationMs > 0 ? layer.durationMs : safeTotal.inMilliseconds,
                    safeTotal.inMilliseconds,
                  ),
            ),
            timelineStart: Duration.zero,
            colorValue: 0xFF30D158,
            layerId: layer.id,
          ),
        );
      } else {
        ovIdx++;
        clips.add(
          TimelineClip(
            id: 'ov_$ovIdx',
            track: TimelineTrackKind.overlay,
            sourceType: TimelineClipSourceType.overlay,
            label: _layerLabel(layer, pluginRegistry: pluginRegistry),
            sourceStart: Duration.zero,
            sourceEnd: safeTotal,
            timelineStart: Duration.zero,
            colorValue: 0xFF64D2FF,
            layerId: layer.id,
          ),
        );
      }
    }

    return TimelineEngine(initialClips: clips, fallbackDuration: safeTotal);
  }

  /// Default sample sequence for standalone demo/testing.
  factory TimelineEngine.sample({
    Duration fallbackDuration = const Duration(seconds: 15),
  }) {
    final safeTotal = fallbackDuration > const Duration(seconds: 1)
        ? fallbackDuration
        : const Duration(seconds: 15);
    final split = Duration(milliseconds: (safeTotal.inMilliseconds * 0.55).round());
    return TimelineEngine(
      fallbackDuration: safeTotal,
      initialClips: [
        TimelineClip(
          id: 'vid_1',
          track: TimelineTrackKind.video,
          sourceType: TimelineClipSourceType.video,
          label: 'clip_01.mp4',
          sourceStart: Duration.zero,
          sourceEnd: split,
          timelineStart: Duration.zero,
          colorValue: 0xFF0A84FF,
        ),
        TimelineClip(
          id: 'vid_2',
          track: TimelineTrackKind.video,
          sourceType: TimelineClipSourceType.video,
          label: 'clip_02.mp4',
          sourceStart: Duration.zero,
          sourceEnd: safeTotal - split,
          timelineStart: split,
          colorValue: 0xFF0A84FF,
        ),
        TimelineClip(
          id: 'ov_1',
          track: TimelineTrackKind.overlay,
          sourceType: TimelineClipSourceType.overlay,
          label: 'Title',
          sourceStart: Duration.zero,
          sourceEnd: Duration(
            milliseconds: math.min(safeTotal.inMilliseconds, 6000),
          ),
          timelineStart: Duration.zero,
          colorValue: 0xFF64D2FF,
        ),
        TimelineClip(
          id: 'aud_1',
          track: TimelineTrackKind.audio,
          sourceType: TimelineClipSourceType.audio,
          label: 'Audio Track',
          sourceStart: Duration.zero,
          sourceEnd: safeTotal,
          timelineStart: Duration.zero,
          colorValue: 0xFF30D158,
        ),
      ],
    );
  }

  static String _basename(String path) {
    final parts = path.split(RegExp(r'[/\\]'));
    final name = parts.isNotEmpty ? parts.last : path;
    return name.isEmpty ? 'Media' : name;
  }

  static String _layerLabel(
    EditorLayer layer, {
    PluginRegistry? pluginRegistry,
  }) =>
      switch (layer) {
        TextLayer l => l.text.trim().isEmpty ? 'Text' : l.text.trim(),
        ImageLayer _ => 'Photo',
        StickerLayer l => l.url.length <= 2 ? l.url : 'Sticker',
        LocationLayer l => l.label.isNotEmpty ? l.label : 'Location',
        LinkLayer l => l.displayLabel,
        DateTimeLayer _ => 'Time',
        PollsLayer l => l.question,
        QuestionLayer l => l.prompt,
        EmojiSliderLayer l => '${l.emoji} Slider',
        CountdownLayer l => l.title,
        ReactionLayer l => '${l.emoji} Reaction',
        TimerLayer l => l.label.isNotEmpty ? l.label : 'Timer',
        _ => (pluginRegistry ?? PluginRegistry.instance).timelineLabel(layer),
      };

  /// Packs video clips end-to-end starting at `Duration.zero` with zero gaps.
  static List<TimelineClip> normalizeVideoTrack(List<TimelineClip> input) {
    final out = <TimelineClip>[];
    var cursor = Duration.zero;
    for (final clip in input) {
      if (clip.track == TimelineTrackKind.video) {
        final packed = clip.copyWith(timelineStart: cursor);
        out.add(packed);
        cursor += packed.duration;
      } else {
        out.add(clip);
      }
    }
    return out;
  }

  /// Chooses clean, non-overlapping major tick spacing for any zoom scale.
  static Duration rulerTickInterval(double pixelsPerSecond) {
    if (pixelsPerSecond >= 160) return const Duration(milliseconds: 500);
    if (pixelsPerSecond >= 52) return const Duration(seconds: 1);
    if (pixelsPerSecond >= 28) return const Duration(seconds: 2);
    if (pixelsPerSecond >= 12) return const Duration(seconds: 5);
    return const Duration(seconds: 10);
  }

  /// Monotonic playhead advancement guarded against zero/negative duration.
  static Duration advancePlayhead(
    Duration current,
    Duration elapsed,
    Duration total, {
    bool loop = true,
  }) {
    if (total <= Duration.zero) return Duration.zero;
    if (elapsed <= Duration.zero) return current;
    final nextMicros = current.inMicroseconds + elapsed.inMicroseconds;
    final totalMicros = total.inMicroseconds;
    if (nextMicros >= totalMicros) {
      return loop
          ? Duration(microseconds: nextMicros % totalMicros)
          : total;
    }
    return Duration(microseconds: nextMicros);
  }

  /// Formats a duration as `MM:SS.t` (tabular monospace-friendly).
  static String formatTime(Duration d) {
    final safe = d.isNegative ? Duration.zero : d;
    final totalTenths = (safe.inMilliseconds / 100).floor();
    final tenths = totalTenths % 10;
    final totalSecs = totalTenths ~/ 10;
    final secs = totalSecs % 60;
    final mins = totalSecs ~/ 60;
    return '${mins.toString().padLeft(2, '0')}:'
        '${secs.toString().padLeft(2, '0')}.$tenths';
  }

  /// Formats a ruler tick label as `MM:SS` (or `MM:SS.5` for half-second ticks).
  static String formatRulerTick(Duration d) {
    final totalMs = d.inMilliseconds;
    final mins = totalMs ~/ 60000;
    final secs = (totalMs % 60000) ~/ 1000;
    final half = (totalMs % 1000) >= 500;
    final base =
        '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
    return half ? '$base.5' : base;
  }

  List<TimelineClip> get clips => List.unmodifiable(_clips);
  String? get selectedClipId => _selectedClipId;
  Duration get playhead => _playhead;
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;

  TimelineTrackState trackState(TimelineTrackKind kind) => _tracks[kind]!;

  List<TimelineClip> clipsForTrack(TimelineTrackKind kind) =>
      _clips.where((c) => c.track == kind).toList();

  TimelineClip? get selectedClip {
    final id = _selectedClipId;
    if (id == null) return null;
    for (final c in _clips) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Furthest end timestamp across all clips (never less than 1 second).
  Duration get totalDuration {
    var maxEnd = Duration.zero;
    for (final clip in _clips) {
      if (clip.timelineEnd > maxEnd) maxEnd = clip.timelineEnd;
    }
    if (maxEnd <= Duration.zero) {
      return _fallbackDuration > Duration.zero
          ? _fallbackDuration
          : const Duration(seconds: 1);
    }
    return maxEnd;
  }

  /// Active clip on [track] intersecting [position] (respecting hidden state).
  TimelineClip? activeClipAt(TimelineTrackKind track, Duration position) {
    final active = activeClipsAt(track, position);
    return active.isEmpty ? null : active.first;
  }

  /// All visible active clips on [track] intersecting [position].
  List<TimelineClip> activeClipsAt(TimelineTrackKind track, Duration position) {
    if (_tracks[track]!.hidden) return const [];
    return _clips
        .where(
          (c) =>
              c.track == track &&
              !(_rowOverrides[c.rowKey]?.hidden ?? false) &&
              c.contains(position),
        )
        .toList();
  }

  /// Ordered non-overlapping visual rows: Video spine first, then each distinct
  /// Overlay element on its own row beneath, then each distinct Audio element.
  List<TimelineRow> get rows {
    final videoClips = <TimelineClip>[];
    final overlayByRow = <String, List<TimelineClip>>{};
    final audioByRow = <String, List<TimelineClip>>{};

    for (final clip in _clips) {
      switch (clip.track) {
        case TimelineTrackKind.video:
          videoClips.add(clip);
        case TimelineTrackKind.overlay:
          (overlayByRow[clip.rowKey] ??= []).add(clip);
        case TimelineTrackKind.audio:
          (audioByRow[clip.rowKey] ??= []).add(clip);
      }
    }

    TimelineRow makeRow(
      String key,
      TimelineTrackKind kind,
      String label,
      List<TimelineClip> rowClips,
      int colorValue,
    ) {
      final trackFlags = _tracks[kind]!;
      final rowFlags = _rowOverrides[key];
      return TimelineRow(
        key: key,
        kind: kind,
        label: label,
        clips: rowClips,
        locked: trackFlags.locked || (rowFlags?.locked ?? false),
        muted: trackFlags.muted || (rowFlags?.muted ?? false),
        hidden: trackFlags.hidden || (rowFlags?.hidden ?? false),
        colorValue: colorValue,
      );
    }

    final result = <TimelineRow>[
      makeRow(
        TimelineClip.videoSpineRowKey,
        TimelineTrackKind.video,
        'Video',
        videoClips,
        0xFF0A84FF,
      ),
    ];

    for (final entry in overlayByRow.entries) {
      final first = entry.value.first;
      result.add(
        makeRow(
          entry.key,
          TimelineTrackKind.overlay,
          first.label,
          entry.value,
          first.colorValue,
        ),
      );
    }

    for (final entry in audioByRow.entries) {
      final first = entry.value.first;
      result.add(
        makeRow(
          entry.key,
          TimelineTrackKind.audio,
          first.label,
          entry.value,
          first.colorValue,
        ),
      );
    }

    return result;
  }

  bool isRowLocked(String rowKey, TimelineTrackKind kind) =>
      _tracks[kind]!.locked || (_rowOverrides[rowKey]?.locked ?? false);

  bool isRowHidden(String rowKey, TimelineTrackKind kind) =>
      _tracks[kind]!.hidden || (_rowOverrides[rowKey]?.hidden ?? false);

  bool isRowMuted(String rowKey, TimelineTrackKind kind) =>
      _tracks[kind]!.muted || (_rowOverrides[rowKey]?.muted ?? false);

  bool isClipLocked(TimelineClip? clip) =>
      clip == null || isRowLocked(clip.rowKey, clip.track);

  bool canSplitAt(String? clipId, Duration position) {
    final clip = clipId == null
        ? null
        : _clips.where((c) => c.id == clipId).firstOrNull;
    if (clip == null || isRowLocked(clip.rowKey, clip.track)) return false;
    return position >= clip.timelineStart + minSplitPiece &&
        position <= clip.timelineEnd - minSplitPiece;
  }

  void setPlayhead(Duration position) {
    final total = totalDuration;
    if (position < Duration.zero) {
      _playhead = Duration.zero;
    } else if (position > total) {
      _playhead = total;
    } else {
      _playhead = position;
    }
  }

  void selectClip(String? clipId) {
    _selectedClipId = clipId;
  }

  /// Snaps [candidate] to `0`, `_playhead`, or neighboring clip edges within [threshold].
  Duration snapPosition(
    Duration candidate, {
    String? excludeClipId,
    Duration threshold = snapThreshold,
  }) {
    final targets = <Duration>[Duration.zero, _playhead];
    for (final clip in _clips) {
      if (clip.id == excludeClipId) continue;
      targets
        ..add(clip.timelineStart)
        ..add(clip.timelineEnd);
    }
    Duration best = candidate;
    int bestDiff = threshold.inMicroseconds + 1;
    for (final t in targets) {
      final diff = (candidate - t).abs().inMicroseconds;
      if (diff <= threshold.inMicroseconds && diff < bestDiff) {
        best = t;
        bestDiff = diff;
      }
    }
    return best < Duration.zero ? Duration.zero : best;
  }

  void _pushHistory() {
    _undoStack.add(
      TimelineSnapshot(
        clips: List<TimelineClip>.of(_clips),
        tracks: Map<TimelineTrackKind, TimelineTrackState>.of(_tracks),
        rowOverrides: Map<String, TimelineTrackState>.of(_rowOverrides),
        selectedClipId: _selectedClipId,
        playhead: _playhead,
      ),
    );
    if (_undoStack.length > maxHistory) _undoStack.removeAt(0);
    _redoStack.clear();
  }

  bool undo() {
    if (_undoStack.isEmpty) return false;
    _redoStack.add(
      TimelineSnapshot(
        clips: List<TimelineClip>.of(_clips),
        tracks: Map<TimelineTrackKind, TimelineTrackState>.of(_tracks),
        rowOverrides: Map<String, TimelineTrackState>.of(_rowOverrides),
        selectedClipId: _selectedClipId,
        playhead: _playhead,
      ),
    );
    final prev = _undoStack.removeLast();
    _clips = prev.clips;
    _tracks = prev.tracks;
    _rowOverrides = prev.rowOverrides;
    _selectedClipId = prev.selectedClipId;
    _playhead = prev.playhead;
    return true;
  }

  bool redo() {
    if (_redoStack.isEmpty) return false;
    _undoStack.add(
      TimelineSnapshot(
        clips: List<TimelineClip>.of(_clips),
        tracks: Map<TimelineTrackKind, TimelineTrackState>.of(_tracks),
        rowOverrides: Map<String, TimelineTrackState>.of(_rowOverrides),
        selectedClipId: _selectedClipId,
        playhead: _playhead,
      ),
    );
    final next = _redoStack.removeLast();
    _clips = next.clips;
    _tracks = next.tracks;
    _rowOverrides = next.rowOverrides;
    _selectedClipId = next.selectedClipId;
    _playhead = next.playhead;
    return true;
  }

  String _nextId(String prefix) => '${prefix}_${_idSeq++}';

  /// Splits [clipId] at [position] preserving exact source timestamps.
  bool splitClipAt(String clipId, Duration position) {
    if (!canSplitAt(clipId, position)) return false;
    final idx = _clips.indexWhere((c) => c.id == clipId);
    if (idx == -1) return false;

    _pushHistory();
    final clip = _clips[idx];
    final splitSource = clip.sourceTimeAt(position);
    final left = clip.copyWith(sourceEnd: splitSource);
    final right = clip.copyWith(
      id: _nextId(clip.track.name.substring(0, 3)),
      sourceStart: splitSource,
      timelineStart: left.timelineEnd,
    );

    final updated = List<TimelineClip>.of(_clips);
    updated[idx] = left;
    updated.insert(idx + 1, right);
    _clips = normalizeVideoTrack(updated);
    _selectedClipId = right.id;
    return true;
  }

  /// Trims head and/or tail of [clipId] by timeline deltas, respecting speed
  /// and [TimelineClip.minDuration]. Call [recordHistory] once per drag start.
  bool trimClip(
    String clipId, {
    Duration? timelineStartDelta,
    Duration? timelineEndDelta,
    bool recordHistory = true,
  }) {
    final idx = _clips.indexWhere((c) => c.id == clipId);
    if (idx == -1) return false;
    final clip = _clips[idx];
    if (isRowLocked(clip.rowKey, clip.track)) return false;

    final safeSpeed = clip.speed.clamp(TimelineClip.minSpeed, TimelineClip.maxSpeed);
    final minSourceSpan = (TimelineClip.minDuration.inMicroseconds * safeSpeed).round();
    var newSourceStart = clip.sourceStart;
    var newSourceEnd = clip.sourceEnd;
    var newTimelineStart = clip.timelineStart;

    if (timelineStartDelta != null && timelineStartDelta != Duration.zero) {
      final srcDelta = (timelineStartDelta.inMicroseconds * safeSpeed).round();
      var candidateStart = clip.sourceStart.inMicroseconds + srcDelta;
      final maxStart = clip.sourceEnd.inMicroseconds - minSourceSpan;
      if (candidateStart > maxStart) candidateStart = maxStart;
      // Allow extending back only to 0 inside source media.
      if (candidateStart < 0) candidateStart = 0;

      final appliedSrcDelta = candidateStart - clip.sourceStart.inMicroseconds;
      final appliedTimelineDelta = (appliedSrcDelta / safeSpeed).round();
      newSourceStart = Duration(microseconds: candidateStart);
      if (clip.track != TimelineTrackKind.video) {
        final nextStartUs = math.max(
          0,
          clip.timelineStart.inMicroseconds + appliedTimelineDelta,
        );
        newTimelineStart = Duration(microseconds: nextStartUs);
      }
    }

    if (timelineEndDelta != null && timelineEndDelta != Duration.zero) {
      final srcDelta = (timelineEndDelta.inMicroseconds * safeSpeed).round();
      var candidateEnd = newSourceEnd.inMicroseconds + srcDelta;
      final minEnd = newSourceStart.inMicroseconds + minSourceSpan;
      if (candidateEnd < minEnd) candidateEnd = minEnd;
      newSourceEnd = Duration(microseconds: candidateEnd);
    }

    if (newSourceStart == clip.sourceStart &&
        newSourceEnd == clip.sourceEnd &&
        newTimelineStart == clip.timelineStart) {
      return false;
    }

    if (recordHistory) _pushHistory();
    final updated = List<TimelineClip>.of(_clips);
    updated[idx] = clip.copyWith(
      sourceStart: newSourceStart,
      sourceEnd: newSourceEnd,
      timelineStart: newTimelineStart,
    );
    _clips = normalizeVideoTrack(updated);
    setPlayhead(_playhead);
    return true;
  }

  /// Captures an undo snapshot before a continuous drag gesture begins.
  void beginGesture() => _pushHistory();

  /// Moves a non-video clip along the timeline (clamped >= 0).
  bool moveClip(
    String clipId,
    Duration newStart, {
    bool snap = true,
    bool recordHistory = false,
  }) {
    final idx = _clips.indexWhere((c) => c.id == clipId);
    if (idx == -1) return false;
    final clip = _clips[idx];
    if (clip.track == TimelineTrackKind.video ||
        isRowLocked(clip.rowKey, clip.track)) {
      return false;
    }
    var target = newStart < Duration.zero ? Duration.zero : newStart;
    if (snap) {
      target = snapPosition(target, excludeClipId: clipId);
    }
    if (target == clip.timelineStart) return false;
    if (recordHistory) _pushHistory();
    final updated = List<TimelineClip>.of(_clips);
    updated[idx] = clip.copyWith(timelineStart: target);
    _clips = updated;
    return true;
  }

  /// Moves a video clip left (`delta = -1`) or right (`delta = +1`) in order.
  bool reorderVideoClip(String clipId, int delta) {
    if (delta == 0 || _tracks[TimelineTrackKind.video]!.locked) return false;
    final videoIndices = <int>[];
    for (int i = 0; i < _clips.length; i++) {
      if (_clips[i].track == TimelineTrackKind.video) videoIndices.add(i);
    }
    final pos = videoIndices.indexWhere((i) => _clips[i].id == clipId);
    if (pos == -1) return false;
    final targetPos = (pos + delta).clamp(0, videoIndices.length - 1);
    if (targetPos == pos) return false;

    _pushHistory();
    final updated = List<TimelineClip>.of(_clips);
    final a = videoIndices[pos];
    final b = videoIndices[targetPos];
    final tmp = updated[a];
    updated[a] = updated[b];
    updated[b] = tmp;
    _clips = normalizeVideoTrack(updated);
    return true;
  }

  /// Updates playback speed for [clipId] and re-packs the video track.
  bool setClipSpeed(String clipId, double speed) {
    final idx = _clips.indexWhere((c) => c.id == clipId);
    if (idx == -1) return false;
    final clip = _clips[idx];
    if (isRowLocked(clip.rowKey, clip.track)) return false;
    final clamped = speed.clamp(TimelineClip.minSpeed, TimelineClip.maxSpeed);
    if ((clamped - clip.speed).abs() < 0.001) return false;

    _pushHistory();
    final updated = List<TimelineClip>.of(_clips);
    updated[idx] = clip.copyWith(speed: clamped);
    _clips = normalizeVideoTrack(updated);
    setPlayhead(_playhead);
    return true;
  }

  /// Appends a new clip (duplicate of selected on its own row, or a 3s video clip).
  TimelineClip? addClip({TimelineClip? template}) {
    final targetTrack = template?.track ?? TimelineTrackKind.video;
    if (_tracks[targetTrack]!.locked) return null;

    _pushHistory();
    final id = _nextId(targetTrack.name.substring(0, 3));
    final newClip = template != null
        ? template.copyWith(
            id: id,
            rowKey: targetTrack == TimelineTrackKind.video
                ? TimelineClip.videoSpineRowKey
                : id,
            label: '${template.label} copy',
            timelineStart: targetTrack == TimelineTrackKind.video
                ? Duration.zero
                : template.timelineStart,
          )
        : TimelineClip(
            id: id,
            track: TimelineTrackKind.video,
            sourceType: TimelineClipSourceType.video,
            label: 'clip_${_idSeq.toString().padLeft(2, '0')}.mp4',
            sourceStart: Duration.zero,
            sourceEnd: const Duration(seconds: 3),
            timelineStart: Duration.zero,
            colorValue: 0xFF0A84FF,
          );

    final updated = List<TimelineClip>.of(_clips)..add(newClip);
    _clips = normalizeVideoTrack(updated);
    _selectedClipId = newClip.id;
    return newClip;
  }

  /// Adds a new overlay widget clip on its own separate non-overlapping row.
  TimelineClip addOverlayClip({
    required String label,
    Duration? start,
    Duration duration = const Duration(seconds: 4),
    String? layerId,
    int colorValue = 0xFF64D2FF,
  }) {
    _pushHistory();
    final id = _nextId('ov');
    final clipStart = start ?? _playhead;
    final safeDuration = duration < TimelineClip.minDuration
        ? TimelineClip.minDuration
        : duration;
    final clip = TimelineClip(
      id: id,
      rowKey: id,
      track: TimelineTrackKind.overlay,
      sourceType: TimelineClipSourceType.overlay,
      label: label,
      sourceStart: Duration.zero,
      sourceEnd: safeDuration,
      timelineStart: clipStart < Duration.zero ? Duration.zero : clipStart,
      colorValue: colorValue,
      layerId: layerId,
    );
    _clips = List<TimelineClip>.of(_clips)..add(clip);
    _selectedClipId = clip.id;
    return clip;
  }

  /// Deletes [clipId] if its row/track is unlocked and re-packs video clips.
  bool deleteClip(String clipId) {
    final idx = _clips.indexWhere((c) => c.id == clipId);
    if (idx == -1) return false;
    final clip = _clips[idx];
    if (isRowLocked(clip.rowKey, clip.track)) return false;

    _pushHistory();
    final updated = List<TimelineClip>.of(_clips)..removeAt(idx);
    _clips = normalizeVideoTrack(updated);
    if (_selectedClipId == clipId) {
      _selectedClipId = _clips.isNotEmpty
          ? _clips[math.min(idx, _clips.length - 1)].id
          : null;
    }
    setPlayhead(_playhead);
    return true;
  }

  void toggleRowLock(String rowKey, TimelineTrackKind kind) {
    if (kind == TimelineTrackKind.video) {
      toggleTrackLock(kind);
      return;
    }
    _pushHistory();
    final cur = _rowOverrides[rowKey] ?? TimelineTrackState(kind: kind);
    _rowOverrides = Map.of(_rowOverrides)
      ..[rowKey] = cur.copyWith(locked: !cur.locked);
  }

  void toggleRowMute(String rowKey, TimelineTrackKind kind) {
    if (kind == TimelineTrackKind.video) {
      toggleTrackMute(kind);
      return;
    }
    _pushHistory();
    final cur = _rowOverrides[rowKey] ?? TimelineTrackState(kind: kind);
    _rowOverrides = Map.of(_rowOverrides)
      ..[rowKey] = cur.copyWith(muted: !cur.muted);
  }

  void toggleRowHidden(String rowKey, TimelineTrackKind kind) {
    if (kind == TimelineTrackKind.video) {
      toggleTrackHidden(kind);
      return;
    }
    _pushHistory();
    final cur = _rowOverrides[rowKey] ?? TimelineTrackState(kind: kind);
    _rowOverrides = Map.of(_rowOverrides)
      ..[rowKey] = cur.copyWith(hidden: !cur.hidden);
  }

  void toggleTrackLock(TimelineTrackKind kind) {
    _pushHistory();
    final cur = _tracks[kind]!;
    _tracks = Map.of(_tracks)..[kind] = cur.copyWith(locked: !cur.locked);
  }

  void toggleTrackMute(TimelineTrackKind kind) {
    _pushHistory();
    final cur = _tracks[kind]!;
    _tracks = Map.of(_tracks)..[kind] = cur.copyWith(muted: !cur.muted);
  }

  void toggleTrackHidden(TimelineTrackKind kind) {
    _pushHistory();
    final cur = _tracks[kind]!;
    _tracks = Map.of(_tracks)..[kind] = cur.copyWith(hidden: !cur.hidden);
  }

  Map<String, dynamic> toJson() => {
        'totalDurationMs': totalDuration.inMilliseconds,
        'clips': _clips.map((c) => c.toJson()).toList(),
        'tracks': {
          for (final entry in _tracks.entries)
            entry.key.name: {
              'locked': entry.value.locked,
              'muted': entry.value.muted,
              'hidden': entry.value.hidden,
            },
        },
      };
}
