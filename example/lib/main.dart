import 'package:flutter/material.dart';
import 'package:story_editor/story_editor.dart';
import 'services/device_camera_service.dart';
import 'services/geolocator_location_fetcher.dart';
import 'services/image_picker_gallery_service.dart';

void main() {
  runApp(const StoryEditorDemoApp());
}

class StoryEditorDemoApp extends StatelessWidget {
  const StoryEditorDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Modular Story Editor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: StoryDesignTokens.obsidian,
        colorScheme: const ColorScheme.dark(
          primary: StoryDesignTokens.azure,
          secondary: StoryDesignTokens.azureGlow,
          surface: StoryDesignTokens.carbon,
          error: StoryDesignTokens.danger,
        ),
      ),
      home: const StoryEditorDemoPage(),
    );
  }
}

class StoryEditorDemoPage extends StatefulWidget {
  const StoryEditorDemoPage({super.key});

  @override
  State<StoryEditorDemoPage> createState() => _StoryEditorDemoPageState();
}

class _StoryEditorDemoPageState extends State<StoryEditorDemoPage> {
  late final StoryEditorController _controller;
  late final CameraController _cameraController;
  late final ImagePickerGalleryService _galleryService;
  Map<StoryPermission, StoryPermissionStatus>? _permStatuses;
  bool _cameraFirst = true;
  bool _bypassPermissions = false;

  @override
  void initState() {
    super.initState();

    // 1. Configure default editor palette and fonts
    StoryEditorConfig.instance = StoryEditorConfig(
      colors: defaultColors,
      fonts: defaultFonts,
    );

    _controller = StoryEditorController();
    _galleryService = ImagePickerGalleryService();
    _cameraController = CameraController(service: DeviceCameraService());

    // Wire host-side services cleanly without bloating core SDK dependencies.
    ImagePlugin.galleryService = _galleryService;
    LocationPlugin.currentLocationFetcher = fetchCurrentDeviceLocation;
    MediaProviderRegistry.instance.registerMusicProvider(const AudiusMusicProvider());
    // Optional free KLIPY key supplied at build time (`--dart-define=KLIPY_API_KEY=...`).
    const klipyKey = String.fromEnvironment('KLIPY_API_KEY');
    if (klipyKey.isNotEmpty) {
      MediaProviderRegistry.instance.registerGifProvider(const KlipyGifProvider(apiKey: klipyKey));
      MediaProviderRegistry.instance.registerStickerProvider(const KlipyStickerProvider(apiKey: klipyKey));
    } else {
      // Keyless fluent-emoji SVG sticker pack works out of the box.
      MediaProviderRegistry.instance.registerStickerProvider(const IconifyStickerProvider());
    }

    // 2. Register Example Addons
    AddonManager.instance.register(ConfettiAddon(), autoEnable: true);
    AddonManager.instance.register(AIMagicAddon(), autoEnable: true);
    AddonManager.instance.initializeAll(
      editorController: _controller,
      cameraController: _cameraController,
    );

    _ensurePermissions();
  }

  Future<void> _ensurePermissions() async {
    final camMic = await PlatformPermissionService.instance.requestCameraAndMic();
    final media = await PlatformPermissionService.instance.requestMediaAccess();
    final location = await PlatformPermissionService.instance.requestLocation();
    if (!mounted) return;
    setState(() {
      _permStatuses = {
        ...camMic,
        StoryPermission.photos: media,
        StoryPermission.location: location,
      };
    });
  }

  @override
  void dispose() {
    _cameraController.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final statuses = _permStatuses;
    if (statuses == null) {
      return const StoryLoadingView(statusLabel: 'CHECKING PERMISSIONS…');
    }

    final camGranted = statuses[StoryPermission.camera] == StoryPermissionStatus.granted;
    final micGranted = statuses[StoryPermission.microphone] == StoryPermissionStatus.granted;
    if ((!camGranted || !micGranted) && !_bypassPermissions) {
      return StoryPermissionsView(
        statuses: statuses,
        onOpenSettings: () async {
          await PlatformPermissionService.instance.openSystemSettings();
          await _ensurePermissions();
        },
        onContinueGalleryOnly: () {
          setState(() {
            _cameraFirst = false;
            _bypassPermissions = true;
          });
        },
      );
    }

    return StoryEditor(
      controller: _controller,
      cameraController: _cameraController,
      galleryService: _galleryService,
      cameraFirst: _cameraFirst, // Opens real hardware camera immediately!
    );
  }
}

TextStyle _buildInterStyle(TextStyle style) =>
    style.copyWith(fontFamily: 'Inter');
TextStyle _buildAbrilFatfaceStyle(TextStyle style) =>
    style.copyWith(fontFamily: 'AbrilFatface');
TextStyle _buildBebasNeueStyle(TextStyle style) =>
    style.copyWith(fontFamily: 'BebasNeue');
TextStyle _buildDancingScriptStyle(TextStyle style) =>
    style.copyWith(fontFamily: 'DancingScript');
TextStyle _buildKolkerBrushStyle(TextStyle style) =>
    style.copyWith(fontFamily: 'KolkerBrush');
TextStyle _buildProtestRevolutionStyle(TextStyle style) =>
    style.copyWith(fontFamily: 'ProtestRevolution');
TextStyle _buildProtestStrikeStyle(TextStyle style) =>
    style.copyWith(fontFamily: 'ProtestStrike');
TextStyle _buildRubikDoodleShadowStyle(TextStyle style) =>
    style.copyWith(fontFamily: 'RubikDoodleShadow');
TextStyle _buildRubikGlitchPopStyle(TextStyle style) =>
    style.copyWith(fontFamily: 'RubikGlitchPop');
TextStyle _buildZenTokyoZooStyle(TextStyle style) =>
    style.copyWith(fontFamily: 'ZenTokyoZoo');

const List<StoryColor> defaultColors = [
  StoryColor(name: 'White', color: Colors.white),
  StoryColor(name: 'Black', color: Colors.black),
  StoryColor(name: 'Red', color: Color.fromARGB(255, 255, 75, 75)),
  StoryColor(name: 'Orange', color: Color.fromARGB(255, 255, 159, 67)),
  StoryColor(name: 'Yellow', color: Color.fromARGB(255, 255, 225, 64)),
  StoryColor(name: 'Green', color: Color.fromARGB(255, 43, 236, 106)),
  StoryColor(name: 'Teal', color: Color.fromARGB(255, 0, 210, 211)),
  StoryColor(name: 'Blue', color: Color.fromARGB(255, 84, 160, 255)),
  StoryColor(name: 'Indigo', color: Color.fromARGB(255, 95, 39, 205)),
  StoryColor(name: 'Purple', color: Color.fromARGB(255, 140, 54, 255)),
  StoryColor(name: 'Pink', color: Color.fromARGB(255, 255, 82, 82)),
];

const List<StoryFont> defaultFonts = [
  StoryFont(name: 'Inter', styleBuilder: _buildInterStyle),
  StoryFont(name: 'AbrilFatface', styleBuilder: _buildAbrilFatfaceStyle),
  StoryFont(name: 'BebasNeue', styleBuilder: _buildBebasNeueStyle),
  StoryFont(name: 'DancingScript', styleBuilder: _buildDancingScriptStyle),
  StoryFont(name: 'KolkerBrush', styleBuilder: _buildKolkerBrushStyle),
  StoryFont(
    name: 'ProtestRevolution',
    styleBuilder: _buildProtestRevolutionStyle,
  ),
  StoryFont(
    name: 'ProtestStrike',
    styleBuilder: _buildProtestStrikeStyle,
    textToShow: 'ProtestStrike',
  ),
  StoryFont(
    name: 'RubikDoodleShadow',
    styleBuilder: _buildRubikDoodleShadowStyle,
  ),
  StoryFont(name: 'RubikGlitchPop', styleBuilder: _buildRubikGlitchPopStyle),
  StoryFont(name: 'ZenTokyoZoo', styleBuilder: _buildZenTokyoZooStyle),
];
