import 'package:flutter/material.dart';

/// Representation of a music track in the library.
class MusicTrack {
  final String id;
  final String title;
  final String artist;
  final String albumArt;
  final String audioUrl;
  final Duration duration;

  const MusicTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.albumArt,
    required this.audioUrl,
    required this.duration,
  });
}

/// Central music manager with curated sample tracks and playback controls.
class MusicManager extends ChangeNotifier {
  static final MusicManager instance = MusicManager._internal();

  MusicManager._internal() {
    _registerDefaultTracks();
  }

  final List<MusicTrack> _tracks = [];
  MusicTrack? _selectedTrack;
  double _volume = 1.0;
  bool _isOriginalVideoMuted = false;
  Duration _trimStart = Duration.zero;

  List<MusicTrack> get tracks => List.unmodifiable(_tracks);
  MusicTrack? get selectedTrack => _selectedTrack;
  double get volume => _volume;
  bool get isOriginalVideoMuted => _isOriginalVideoMuted;
  Duration get trimStart => _trimStart;

  void selectTrack(MusicTrack track) {
    _selectedTrack = track;
    notifyListeners();
  }

  void removeTrack() {
    _selectedTrack = null;
    notifyListeners();
  }

  void setVolume(double vol) {
    _volume = vol.clamp(0.0, 1.0);
    notifyListeners();
  }

  void toggleMuteOriginalVideo() {
    _isOriginalVideoMuted = !_isOriginalVideoMuted;
    notifyListeners();
  }

  void setTrimStart(Duration start) {
    _trimStart = start;
    notifyListeners();
  }

  void _registerDefaultTracks() {
    _tracks.addAll([
      const MusicTrack(
        id: 'track_1',
        title: 'Golden Sunset',
        artist: 'Lo-Fi Chill Beats',
        albumArt: 'assets/img.jpg',
        audioUrl: 'assets/audio_1.mp3',
        duration: Duration(seconds: 180),
      ),
      const MusicTrack(
        id: 'track_2',
        title: 'Neon Nights',
        artist: 'Cyber Synthwave',
        albumArt: 'assets/img.jpg',
        audioUrl: 'assets/audio_2.mp3',
        duration: Duration(seconds: 145),
      ),
      const MusicTrack(
        id: 'track_3',
        title: 'Summer Breeze',
        artist: 'Acoustic Joy',
        albumArt: 'assets/img.jpg',
        audioUrl: 'assets/audio_3.mp3',
        duration: Duration(seconds: 210),
      ),
      const MusicTrack(
        id: 'track_4',
        title: 'Future Vibes',
        artist: 'Electronic Wave',
        albumArt: 'assets/img.jpg',
        audioUrl: 'assets/audio_4.mp3',
        duration: Duration(seconds: 160),
      ),
    ]);
  }
}
