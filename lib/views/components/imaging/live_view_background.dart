import 'package:auto_size_text/auto_size_text.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:go_router/go_router.dart';
import 'package:momento_booth/extensions/build_context_extension.dart';
import 'package:momento_booth/extensions/go_router_extension.dart';
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/_all.dart';
import 'package:momento_booth/models/settings.dart';
import 'package:momento_booth/models/subsystem_status.dart';
import 'package:momento_booth/views/components/imaging/live_view.dart';
import 'package:momento_booth/views/components/indicators/pill_container.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/gallery_screen/gallery_screen.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/manual_collage_screen/manual_collage_screen.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/multi_capture_screen/multi_capture_screen.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/photo_details_screen/photo_details_screen.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/recording_countdown_screen/recording_countdown_screen.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/single_capture_screen/single_capture_screen.dart';

class LiveViewBackground extends StatefulWidget {

  final Widget child;

  const LiveViewBackground({
    super.key,
    required this.child,
  });

  @override
  State<LiveViewBackground> createState() => _LiveViewBackgroundState();

}

class _LiveViewBackgroundState extends State<LiveViewBackground> {

  late GoRouterDelegate _routerDelegate;

  bool get _showLiveViewBackground {
    final loc = GoRouter.of(context).currentLocation;
    return getIt<PhotosManager>().showLiveViewBackground &&
      !(loc == GalleryScreen.defaultRoute ||
        loc == ManualCollageScreen.defaultRoute ||
        loc.startsWith('${PhotoDetailsScreen.defaultRoute}/'));
  }

  /// Guests should not be distracted while their picture is taken. This covers the whole capture screen, so a
  /// notification does not flash between the photos of a collage either.
  bool get _isCapturing {
    final path = Uri.parse(GoRouter.of(context).currentLocation).path;
    return const [
      SingleCaptureScreen.defaultRoute,
      MultiCaptureScreen.defaultRoute,
      RecordingCountdownScreen.defaultRoute,
    ].contains(path);
  }

  BackgroundBlur get _backgroundBlur => getIt<SettingsManager>().settings.ui.backgroundBlur;

  SubsystemStatus get _liveViewState => getIt<LiveViewManager>().subsystemStatus;

  @override
  void initState() {
    super.initState();
    _routerDelegate = GoRouter.of(context).routerDelegate..addListener(_routerListener);
  }

  void _routerListener() => WidgetsBinding.instance.addPostFrameCallback((_) => setState(() {}));

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        _viewState,
        widget.child,
        _statusOverlay,
        _notificationOverlay,
      ],
    );
  }

  Widget get _statusOverlay {
    return Padding(
      padding: const EdgeInsets.all(30),
      child: Observer(
        builder: (context) => Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (InfoBar notification in getIt<NotificationsManager>().statusNotifications) ...[
              notification,
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }

  Widget get _notificationOverlay {
    // Guests can still tap the buttons behind a notification.
    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Observer(
            builder: (context) => PillContainer(
              text: getIt<NotificationsManager>().notification,
              visible: !_isCapturing && getIt<NotificationsManager>().notification.isNotEmpty,
            ),
          ),
        ),
      ),
    );
  }

  Widget get _viewState {
    return Observer(builder: (context) {
      return switch (_liveViewState) {
        SubsystemStatusBusy _ => _initializingState,
        SubsystemStatusError error => _errorState(Colors.red, error.message),
        SubsystemStatusOk _ || SubsystemStatusWarning _ => _streamingState,
        _ => throw Exception('Unsupported subsystem status $_liveViewState'),
      };
    });
  }

  Widget get _initializingState {
    return Center(
      child: ProgressRing(activeColor: getIt<ProjectManager>().settings.primaryColor),
    );
  }

  Widget _errorState(Color color, String? message) {
    return ColoredBox(
      color: color,
      child: Center(
        child: AutoSizeText(
          message ?? "Camera could not be found\r\n\r\nor\r\n\r\nconnection broken!",
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget get _streamingState {
    if (getIt<LiveViewManager>().lastFrameWasInvalid) {
      return _errorState(Colors.green, "Could not decode webcam data");
    }

    String location = GoRouter.of(context).currentLocation;
    double blurSigma = context.theme.screenLiveViewBlur(location);

    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        if (_backgroundBlur == BackgroundBlur.textureBlur)
          const LiveView(fit: BoxFit.cover, blurSigma: 8),
        AnimatedOpacity(
          duration: const Duration(milliseconds: 300),
          opacity: _showLiveViewBackground ? 1 : 0,
          curve: Curves.ease,
          child: TweenAnimationBuilder(
            tween: Tween<double>(begin: 0.0, end: blurSigma),
            duration: const Duration(milliseconds: 300),
            curve: Curves.ease,
            builder: (_, value, _) {
              return LiveView(fit: BoxFit.contain, blurSigma: value, showOverlay: true);
            }
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _routerDelegate.removeListener(_routerListener);
    super.dispose();
  }

}
