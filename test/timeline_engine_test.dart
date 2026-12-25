import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:story_editor/story_editor.dart';

void main() {
  group('TimelineEngine algorithms', () {
    test('normalizeVideoTrack packs video clips sequentially with zero gaps', () {
      final engine = TimelineEngine(
        initialClips: const [
          TimelineClip(
            id: 'v1',
            track: TimelineTrackKind.video,
            sourceType: TimelineClipSourceType.video,
            label: 'a.mp4',
            sourceStart: Duration.zero,
            sourceEnd: Duration(seconds: 4),
            timelineStart: Duration(seconds: 2),
          ),
          TimelineClip(
            id: 'v2',
            track: TimelineTrackKind.video,
            sourceType: TimelineClipSourceType.video,
            label: 'b.mp4',
            sourceStart: Duration.zero,
            sourceEnd: Duration(seconds: 6),
            timelineStart: Duration(seconds: 12),
          ),
        ],
      );

      final vids = engine.clipsForTrack(TimelineTrackKind.video);
      expect(vids[0].timelineStart, Duration.zero);
      expect(vids[0].timelineEnd, const Duration(seconds: 4));
      expect(vids[1].timelineStart, const Duration(seconds: 4));
      expect(vids[1].timelineEnd, const Duration(seconds: 10));
      expect(engine.totalDuration, const Duration(seconds: 10));
    });

    test('splitClipAt preserves exact source timestamps at 2.0x speed and guards edges', () {
      final engine = TimelineEngine(
        initialClips: const [
          TimelineClip(
            id: 'v1',
            track: TimelineTrackKind.video,
            sourceType: TimelineClipSourceType.video,
            label: 'fast.mp4',
            sourceStart: Duration.zero,
            sourceEnd: Duration(seconds: 10),
            timelineStart: Duration.zero,
            speed: 2.0,
          ),
        ],
      );
      // Effective timeline duration is 5s.
      expect(engine.totalDuration, const Duration(seconds: 5));
      expect(engine.splitClipAt('v1', const Duration(milliseconds: 100)), isFalse);
      expect(engine.splitClipAt('v1', const Duration(milliseconds: 4900)), isFalse);

      expect(engine.splitClipAt('v1', const Duration(seconds: 2)), isTrue);
      final vids = engine.clipsForTrack(TimelineTrackKind.video);
      expect(vids.length, 2);
      // At 2.0x speed, 2s on timeline == 4s in source!
      expect(vids[0].sourceEnd, const Duration(seconds: 4));
      expect(vids[1].sourceStart, const Duration(seconds: 4));
      expect(vids[1].sourceEnd, const Duration(seconds: 10));
      expect(vids[1].timelineStart, const Duration(seconds: 2));
      expect(engine.totalDuration, const Duration(seconds: 5));
    });

    test('trimClip respects minDuration, locked track, and re-packs video track', () {
      final engine = TimelineEngine(
        initialClips: const [
          TimelineClip(
            id: 'v1',
            track: TimelineTrackKind.video,
            sourceType: TimelineClipSourceType.video,
            label: 'a.mp4',
            sourceStart: Duration.zero,
            sourceEnd: Duration(seconds: 4),
            timelineStart: Duration.zero,
          ),
          TimelineClip(
            id: 'v2',
            track: TimelineTrackKind.video,
            sourceType: TimelineClipSourceType.video,
            label: 'b.mp4',
            sourceStart: Duration.zero,
            sourceEnd: Duration(seconds: 4),
            timelineStart: Duration(seconds: 4),
          ),
        ],
      );

      expect(
        engine.trimClip('v1', timelineEndDelta: const Duration(seconds: -1)),
        isTrue,
      );
      var vids = engine.clipsForTrack(TimelineTrackKind.video);
      expect(vids[0].duration, const Duration(seconds: 3));
      expect(vids[1].timelineStart, const Duration(seconds: 3));

      // Clamp to minDuration (300ms).
      engine.trimClip('v1', timelineEndDelta: const Duration(seconds: -10));
      vids = engine.clipsForTrack(TimelineTrackKind.video);
      expect(vids[0].duration, TimelineClip.minDuration);

      // Lock blocks edits.
      engine.toggleTrackLock(TimelineTrackKind.video);
      expect(
        engine.trimClip('v1', timelineEndDelta: const Duration(seconds: 2)),
        isFalse,
      );
    });

    test('moveClip snaps to playhead and clamps >= 0', () {
      final engine = TimelineEngine.sample();
      engine.setPlayhead(const Duration(seconds: 5));
      expect(
        engine.moveClip('ov_1', const Duration(milliseconds: 5090), snap: true),
        isTrue,
      );
      final ov = engine.clipsForTrack(TimelineTrackKind.overlay).first;
      expect(ov.timelineStart, const Duration(seconds: 5));

      engine.moveClip('ov_1', const Duration(seconds: -3), snap: false);
      expect(
        engine.clipsForTrack(TimelineTrackKind.overlay).first.timelineStart,
        Duration.zero,
      );
    });

    test('reorder, speed, delete, undo and redo round-trip cleanly', () {
      final engine = TimelineEngine.sample(
        fallbackDuration: const Duration(seconds: 10),
      );
      final initialFirst = engine.clipsForTrack(TimelineTrackKind.video).first.id;
      expect(engine.reorderVideoClip(initialFirst, 1), isTrue);
      expect(engine.clipsForTrack(TimelineTrackKind.video)[1].id, initialFirst);

      expect(engine.setClipSpeed(initialFirst, 2.0), isTrue);
      expect(engine.setClipSpeed(initialFirst, 99.0), isTrue); // clamped to 4.0
      final fast = engine.clips.firstWhere((c) => c.id == initialFirst);
      expect(fast.speed, TimelineClip.maxSpeed);

      expect(engine.deleteClip(initialFirst), isTrue);
      expect(engine.clips.any((c) => c.id == initialFirst), isFalse);

      expect(engine.undo(), isTrue);
      expect(engine.clips.any((c) => c.id == initialFirst), isTrue);
      expect(engine.redo(), isTrue);
      expect(engine.clips.any((c) => c.id == initialFirst), isFalse);
    });

    test('advancePlayhead handles monotonic delta, looping, and zero duration', () {
      expect(
        TimelineEngine.advancePlayhead(
          const Duration(seconds: 2),
          const Duration(milliseconds: 500),
          Duration.zero,
        ),
        Duration.zero,
      );
      expect(
        TimelineEngine.advancePlayhead(
          const Duration(seconds: 9),
          const Duration(seconds: 2),
          const Duration(seconds: 10),
          loop: true,
        ),
        const Duration(seconds: 1),
      );
      expect(
        TimelineEngine.advancePlayhead(
          const Duration(seconds: 9),
          const Duration(seconds: 2),
          const Duration(seconds: 10),
          loop: false,
        ),
        const Duration(seconds: 10),
      );
    });

    test('rulerTickInterval adapts across zoom levels', () {
      expect(TimelineEngine.rulerTickInterval(200), const Duration(milliseconds: 500));
      expect(TimelineEngine.rulerTickInterval(60), const Duration(seconds: 1));
      expect(TimelineEngine.rulerTickInterval(36), const Duration(seconds: 2));
      expect(TimelineEngine.rulerTickInterval(16), const Duration(seconds: 5));
      expect(TimelineEngine.rulerTickInterval(8), const Duration(seconds: 10));
    });

    test('fromEditor puts every overlay and audio element on its own row without overlap', () {
      final controller = StoryEditorController(
        initialState: EditorState(
          layers: [
            TextLayer(id: 't1', text: 'Title'),
            LocationLayer(id: 'loc1', label: 'Tokyo'),
            PollsLayer(id: 'p1', question: 'Yes or No?'),
          ],
        ),
      );
      addTearDown(controller.dispose);

      final engine = TimelineEngine.fromEditor(controller: controller);
      final rows = engine.rows;
      // Video spine + 3 distinct overlay rows beneath it.
      expect(rows.length, 4);
      expect(rows[0].kind, TimelineTrackKind.video);
      expect(rows[1].label, 'Title');
      expect(rows[2].label, 'Tokyo');
      expect(rows[3].label, 'Yes or No?');
      expect(rows.map((r) => r.key).toSet().length, 4);

      // Splitting an overlay keeps both halves on the same row.
      final locClip = rows[2].clips.first;
      expect(engine.splitClipAt(locClip.id, const Duration(seconds: 5)), isTrue);
      expect(engine.rows.length, 4);
      expect(engine.rows[2].clips.length, 2);

      // Per-row hide/lock isolates Tokyo without affecting Title or Poll.
      engine.toggleRowHidden(rows[2].key, TimelineTrackKind.overlay);
      engine.toggleRowLock(rows[2].key, TimelineTrackKind.overlay);
      final active = engine.activeClipsAt(TimelineTrackKind.overlay, const Duration(seconds: 1));
      expect(active.map((c) => c.label), containsAll(['Title', 'Yes or No?']));
      expect(active.map((c) => c.label), isNot(contains('Tokyo')));
      expect(engine.isRowLocked(rows[1].key, TimelineTrackKind.overlay), isFalse);
      expect(engine.isRowLocked(rows[2].key, TimelineTrackKind.overlay), isTrue);
    });
  });

  testWidgets('VideoTimelineScreen separates rows, minimizes unselected to lines, and adds Poll widget', (tester) async {
    Map<String, dynamic>? latestJson;
    final controller = StoryEditorController(
      initialState: EditorState(
        layers: [
          TextLayer(id: 'txt_1', text: 'Intro Title'),
        ],
      ),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: VideoTimelineScreen(
          controller: controller,
          totalDuration: const Duration(seconds: 10),
          onTimelineChanged: (j) => latestJson = j,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Timeline'), findsOneWidget);
    expect(find.text('Intro Title'), findsWidgets);
    expect(find.text('1.0×'), findsOneWidget);

    // Initially Video row is expanded (48px) and Intro Title row is minimized (18px).
    final videoLane = tester.getSize(find.byKey(const ValueKey('lane_video_spine')));
    final ovLane = tester.getSize(find.byKey(const ValueKey('lane_ov_1')));
    expect(videoLane.height, 48.0);
    expect(ovLane.height, 18.0);

    // Tapping minimized overlay row header expands it and minimizes Video row to a line.
    await tester.tap(find.byKey(const ValueKey('hdr_ov_1')));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(const ValueKey('lane_video_spine'))).height, 18.0);
    expect(tester.getSize(find.byKey(const ValueKey('lane_ov_1'))).height, 48.0);

    // Re-select video spine row for split/delete/undo checks.
    await tester.tap(find.byKey(const ValueKey('hdr_video_spine')));
    await tester.pumpAndSettle();

    // Zoom in changes zoom indicator.
    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pump();
    expect(find.text('1.3×'), findsOneWidget);

    // Step forward into the video clip so Split becomes enabled, then split!
    for (int i = 0; i < 6; i++) {
      await tester.tap(find.byTooltip('Step forward'));
    }
    await tester.pump();
    await tester.tap(find.text('Split'));
    await tester.pump();
    expect(latestJson, isNotNull);
    final splitVids = (latestJson!['clips'] as List)
        .where((c) => c['track'] == 'video')
        .toList();
    expect(splitVids.length, 2);

    // Delete removes the newly split clip; Undo restores it.
    await tester.tap(find.text('Delete'));
    await tester.pump();
    final afterDelete = (latestJson!['clips'] as List)
        .where((c) => c['track'] == 'video')
        .toList();
    expect(afterDelete.length, 1);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    final afterUndo = (latestJson!['clips'] as List)
        .where((c) => c['track'] == 'video')
        .toList();
    expect(afterUndo.length, 2);

    // Add Poll widget directly from the Timeline bottom bar -> creates a new separate row!
    await tester.tap(find.text('Poll'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Coffee or Tea?');
    await tester.tap(find.text('Add Poll'));
    await tester.pumpAndSettle();
    expect(controller.layers.whereType<PollsLayer>().length, 1);
    expect(find.text('Coffee or Tea?'), findsWidgets);
    // Video spine automatically collapses down to a line when the new Poll row is selected.
    expect(tester.getSize(find.byKey(const ValueKey('lane_video_spine'))).height, 18.0);
  });
}
