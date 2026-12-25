import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/config.dart';
import '../../permissions/permission_service.dart';
import '../../themes/story_design_tokens.dart';
import '../../widgets/hud_primitives.dart';

/// Skeleton loading view matching Penpot board `H1 · Loading State`.
class StoryLoadingView extends StatelessWidget {
  final String statusLabel;

  const StoryLoadingView({
    super.key,
    this.statusLabel = 'INITIALIZING…',
  });

  @override
  Widget build(BuildContext context) {
    final customLoading = StoryEditorConfig.of(context).builders?.loadingBuilder;
    if (customLoading != null) {
      return customLoading(context, statusLabel);
    }
    return ColoredBox(
      color: StoryDesignTokens.obsidian,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _box(118, 28, 8),
                  const Spacer(),
                  _circle(40),
                  const SizedBox(width: 8),
                  _circle(40),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(5, (_) => _circle(56)),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: GridView.count(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.75,
                  physics: const NeverScrollableScrollPhysics(),
                  children: List.generate(4, (_) => _box(double.infinity, double.infinity, 18)),
                ),
              ),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: StoryDesignTokens.carbon,
                    borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
                    border: StoryDesignTokens.hairlineBorder(0.08),
                  ),
                  child: Text(
                    statusLabel,
                    style: StoryDesignTokens.monoStyle(10, color: StoryDesignTokens.inkMuted),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _box(double w, double h, double r) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: StoryDesignTokens.graphite,
          borderRadius: BorderRadius.circular(r),
        ),
      );

  Widget _circle(double d) => Container(
        width: d,
        height: d,
        decoration: const BoxDecoration(
          color: StoryDesignTokens.graphite,
          shape: BoxShape.circle,
        ),
      );
}

/// Calm empty recovery state matching Penpot board `H2 · Empty State`.
class StoryEmptyView extends StatelessWidget {
  final VoidCallback onOpenCamera;
  final VoidCallback onImportMedia;

  const StoryEmptyView({
    super.key,
    required this.onOpenCamera,
    required this.onImportMedia,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: StoryDesignTokens.obsidian,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 156,
                height: 224,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: StoryDesignTokens.carbon,
                  borderRadius: BorderRadius.circular(24),
                  border: StoryDesignTokens.hairlineBorder(0.14),
                ),
                child: Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: StoryDesignTokens.graphite,
                    shape: BoxShape.circle,
                    border: StoryDesignTokens.hairlineBorder(0.1),
                  ),
                  child: const Icon(LucideIcons.image,
                      color: StoryDesignTokens.inkSecondary, size: 24),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Start your story',
                style: StoryDesignTokens.uiStyle(22, weight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'Capture media with the camera, pick from your gallery, or open a saved .story.json draft.',
                textAlign: TextAlign.center,
                style: StoryDesignTokens.uiStyle(
                  13,
                  color: StoryDesignTokens.inkMuted,
                  weight: FontWeight.w400,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: GlassPillButton(
                  label: 'Open Camera',
                  icon: LucideIcons.camera,
                  primary: true,
                  height: 48,
                  onPressed: onOpenCamera,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: GlassPillButton(
                  label: 'Import Media',
                  icon: LucideIcons.folder,
                  height: 48,
                  onPressed: onImportMedia,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Diagnostic error state matching Penpot board `H3 · Error State`.
class StoryErrorView extends StatelessWidget {
  final String title;
  final String message;
  final String? code;
  final VoidCallback onRetry;
  final VoidCallback? onSaveDraft;

  const StoryErrorView({
    super.key,
    this.title = 'Export failed',
    required this.message,
    this.code,
    required this.onRetry,
    this.onSaveDraft,
  });

  @override
  Widget build(BuildContext context) {
    final customError = StoryEditorConfig.of(context).builders?.errorBuilder;
    if (customError != null) {
      return customError(context, code ?? message, onRetry);
    }
    return ColoredBox(
      color: StoryDesignTokens.obsidian,
      child: Center(
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: StoryDesignTokens.carbon,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: StoryDesignTokens.danger.withValues(alpha: 0.4)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: StoryDesignTokens.dangerSoft,
                  shape: BoxShape.circle,
                  border: Border.all(color: StoryDesignTokens.danger.withValues(alpha: 0.65)),
                ),
                child: const Icon(LucideIcons.triangleAlert,
                    color: StoryDesignTokens.danger, size: 30),
              ),
              const SizedBox(height: 18),
              Text(title, style: StoryDesignTokens.uiStyle(20, weight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: StoryDesignTokens.uiStyle(
                  13,
                  color: StoryDesignTokens.inkSecondary,
                  weight: FontWeight.w400,
                ),
              ),
              if (code != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0A0D),
                    borderRadius: BorderRadius.circular(12),
                    border: StoryDesignTokens.hairlineBorder(0.08),
                  ),
                  child: Text(
                    code!,
                    style: StoryDesignTokens.monoStyle(10.5, color: const Color(0xFFFCA5A5)),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: GlassPillButton(
                  label: 'Retry Export',
                  icon: LucideIcons.refreshCw,
                  primary: true,
                  height: 46,
                  onPressed: onRetry,
                ),
              ),
              if (onSaveDraft != null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: GlassPillButton(
                    label: 'Save Draft Project Instead',
                    height: 42,
                    onPressed: onSaveDraft,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Contextual OS permission view matching Penpot board `H4 · Permissions State`.
class StoryPermissionsView extends StatelessWidget {
  final Map<StoryPermission, StoryPermissionStatus> statuses;
  final VoidCallback onOpenSettings;
  final VoidCallback onContinueGalleryOnly;

  const StoryPermissionsView({
    super.key,
    required this.statuses,
    required this.onOpenSettings,
    required this.onContinueGalleryOnly,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: StoryDesignTokens.obsidian,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 28),
              Text(
                'Enable Media Access',
                style: StoryDesignTokens.uiStyle(26, weight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'Grant only what you need. Each permission is requested contextually via PermissionService.',
                style: StoryDesignTokens.uiStyle(
                  13,
                  color: StoryDesignTokens.inkSecondary,
                  weight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: 24),
              _permCard(LucideIcons.camera, 'Camera', 'Capture photos & video',
                  statuses[StoryPermission.camera] ?? StoryPermissionStatus.denied),
              const SizedBox(height: 12),
              _permCard(LucideIcons.mic, 'Microphone', 'Video audio & voiceovers',
                  statuses[StoryPermission.microphone] ?? StoryPermissionStatus.denied),
              const SizedBox(height: 12),
              _permCard(LucideIcons.image, 'Photo Library', 'Pick media & save exports',
                  statuses[StoryPermission.photos] ?? StoryPermissionStatus.denied),
              const SizedBox(height: 12),
              _permCard(LucideIcons.mapPin, 'Location', 'Tag places on stories',
                  statuses[StoryPermission.location] ?? StoryPermissionStatus.denied),
              const Spacer(),
              GlassPillButton(
                label: 'Open System Settings',
                icon: LucideIcons.settings,
                primary: true,
                height: 50,
                onPressed: onOpenSettings,
              ),
              const SizedBox(height: 12),
              GlassPillButton(
                label: 'Continue with Gallery Only',
                height: 46,
                onPressed: onContinueGalleryOnly,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _permCard(
    IconData icon,
    String title,
    String desc,
    StoryPermissionStatus status,
  ) {
    final (label, col) = switch (status) {
      StoryPermissionStatus.granted => ('ALLOWED', StoryDesignTokens.success),
      StoryPermissionStatus.permanentlyDenied => ('BLOCKED', StoryDesignTokens.danger),
      _ => ('DENIED', StoryDesignTokens.amber),
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: StoryDesignTokens.carbon,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: status == StoryPermissionStatus.granted
              ? StoryDesignTokens.success.withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.1),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: col.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: col, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: StoryDesignTokens.uiStyle(14.5, weight: FontWeight.w600)),
                Text(
                  desc,
                  style: StoryDesignTokens.uiStyle(
                    11.5,
                    color: StoryDesignTokens.inkMuted,
                    weight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: col.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(StoryDesignTokens.radiusPill),
            ),
            child: Text(
              label,
              style: StoryDesignTokens.monoStyle(9.5, color: col, weight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
