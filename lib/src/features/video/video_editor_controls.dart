import 'package:flutter/material.dart';
import '../../themes/story_design_tokens.dart';

/// Video editing and trimming controls sheet for video story assets.
class VideoEditorControls extends StatefulWidget {
  final Duration totalDuration;
  final Duration initialStart;
  final Duration initialEnd;
  final double initialSpeed;
  final bool initialMuted;
  final void Function({
    required Duration start,
    required Duration end,
    required double speed,
    required bool isMuted,
  }) onApply;

  const VideoEditorControls({
    super.key,
    required this.totalDuration,
    this.initialStart = Duration.zero,
    this.initialEnd = const Duration(seconds: 15),
    this.initialSpeed = 1.0,
    this.initialMuted = false,
    required this.onApply,
  });

  @override
  State<VideoEditorControls> createState() => _VideoEditorControlsState();
}

class _VideoEditorControlsState extends State<VideoEditorControls> {
  late double _startSec;
  late double _endSec;
  late double _speed;
  late bool _isMuted;

  @override
  void initState() {
    super.initState();
    final maxSec = widget.totalDuration.inSeconds > 0
        ? widget.totalDuration.inSeconds.toDouble()
        : 15.0;
    _startSec = widget.initialStart.inSeconds.toDouble().clamp(0.0, maxSec);
    _endSec = widget.initialEnd.inSeconds.toDouble().clamp(_startSec + 1, maxSec);
    _speed = widget.initialSpeed;
    _isMuted = widget.initialMuted;
  }

  @override
  Widget build(BuildContext context) {
    final maxDurationSec = widget.totalDuration.inSeconds > 0
        ? widget.totalDuration.inSeconds.toDouble()
        : 15.0;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Color(0xFF1E1E2C),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Trim Video & Playback',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              TextButton(
                onPressed: () {
                  widget.onApply(
                    start: Duration(seconds: _startSec.toInt()),
                    end: Duration(seconds: _endSec.toInt()),
                    speed: _speed,
                    isMuted: _isMuted,
                  );
                  Navigator.pop(context);
                },
                child: const Text('Apply', style: TextStyle(color: Colors.amberAccent)),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Trimming Range Slider
          Text(
            'Timeline: ${_startSec.toInt()}s - ${_endSec.toInt()}s (Clip: ${(_endSec - _startSec).toInt()}s)',
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          RangeSlider(
            values: RangeValues(_startSec, _endSec),
            min: 0.0,
            max: maxDurationSec,
            activeColor: Colors.amberAccent,
            inactiveColor: Colors.white24,
            onChanged: (values) {
              if (values.end - values.start >= 1.0) {
                setState(() {
                  _startSec = values.start;
                  _endSec = values.end;
                });
              }
            },
          ),

          const SizedBox(height: 16),

          // Speed Selector
          const Text(
            'Playback Speed',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildSpeedChip(0.5),
              const SizedBox(width: 8),
              _buildSpeedChip(1.0),
              const SizedBox(width: 8),
              _buildSpeedChip(1.5),
              const SizedBox(width: 8),
              _buildSpeedChip(2.0),
            ],
          ),

          const SizedBox(height: 16),

          // Audio Mute Toggle
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Mute Video Audio',
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
              Switch(
                value: _isMuted,
                activeThumbColor: StoryDesignTokens.azureGlow,
                onChanged: (val) => setState(() => _isMuted = val),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildSpeedChip(double speed) {
    final isSelected = _speed == speed;
    return ChoiceChip(
      label: Text('${speed}x', style: TextStyle(color: isSelected ? Colors.black : Colors.white)),
      selected: isSelected,
      selectedColor: Colors.amberAccent,
      backgroundColor: Colors.white12,
      onSelected: (_) => setState(() => _speed = speed),
    );
  }
}
