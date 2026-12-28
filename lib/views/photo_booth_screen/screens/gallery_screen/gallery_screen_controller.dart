import 'dart:convert';
import 'dart:io';

import 'package:collection/collection.dart';
import 'package:http/http.dart' as http;
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/settings_manager.dart';
import 'package:momento_booth/models/app_action.dart';
import 'package:momento_booth/models/app_action_call.dart';
import 'package:momento_booth/models/app_action_example.dart';
import 'package:momento_booth/models/gallery_image.dart';
import 'package:momento_booth/utils/speech_phrases.dart';
import 'package:momento_booth/views/base/screen_controller_base.dart';
import 'package:momento_booth/views/components/dialogs/find_face_dialog.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/gallery_screen/gallery_screen_view_model.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/photo_details_screen/photo_details_screen.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/start_screen/start_screen.dart';
import 'package:path/path.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

class GalleryScreenController extends ScreenControllerBase<GalleryScreenViewModel> {

  @override
  String get scopeName => "Gallery Screen";

  @override
  List<AppAction> get actions => [
    AppAction(
      name: "open_latest_picture",
      callback: (_, response) => openLatestPhoto() ? response(true, "Opened latest picture for viewing") : response(false, "There is no picture to open"),
      title: "Open Latest Picture",
      description: "View the most recently captured picture.",
      examples: const ["latest", "most recent", "last photo", "last picture", "open latest"].map((phrase) => AppActionExample(phrase: phrase)).toList(),
    ),
    AppAction(
      name: "back",
      callback: (_, response) { onPressedBack(); response(true, "Back button pressed"); },
      title: "Back",
      description: "Return to the previous screen.",
      examples: backPhrasesExamples,
    ),
  ];

  // Initialization/Deinitialization

  GalleryScreenController({
    required super.viewModel,
    required super.contextAccessor,
  });

  void openPhoto(File file) {
    final String filename = basename(file.path);
    logDebug("Opening photo $filename");
    registerActionCall(AppActionCall(tool: "open_photo", arguments: {"filename": filename}));
    router.push("${PhotoDetailsScreen.defaultRoute}/$filename");
  }

  /// Returns whether there was a photo to open.
  bool openLatestPhoto() {
    // The first photo is not the latest one when the gallery is sorted by the number of people.
    final latestPhoto = maxBy(viewModel.imageGroups?.expand((group) => group.images) ?? const <GalleryImage>[], (image) => image.createdDate);
    if (latestPhoto == null) {
      logDebug("No photo to open");
      return false;
    }
    openPhoto(latestPhoto.file);
    return true;
  }

  void onPressedBack() {
    registerActionCall(const AppActionCall(tool: "back"));
    if (router.canPop()) {
      router.pop();
      // The screen stays around during its closing animation, but its actions no longer apply.
      popActions();
    } else {
      router.go(StartScreen.defaultRoute);
    }
  }

  Future<void> filterWithFaces() async {
    var baseUri = Uri.parse(getIt<SettingsManager>().settings.faceRecognition.serverUrl);
    try {
      var response = await http.get(baseUri.resolve("get-matching-imgs"));
      if (response.statusCode == 200) {
        var matchingImages = jsonDecode(response.body) as List<dynamic>?;
        var matchingImagesStrings = matchingImages!.cast<String>().toList();
        logDebug("Matching images: $matchingImagesStrings");
        viewModel.filterImages(matchingImagesStrings);
      } else {
        throw Exception("Failed to get matching images, status code: ${response.statusCode}");
      }
    } catch (e, s) {
      logError("Failed to get matching images: $e");
      await Sentry.captureException(e, stackTrace: s);
    }
  }

  void clearImageFilter() {
    viewModel..imageNames = null
             ..findImages();
  }

  void onFindMyFace() {
    showUserDialog(
      barrierDismissible: true,
      dialog: FindFaceDialog(
        title: 'Smile',
        onSuccess: () {
          navigator.pop();
          filterWithFaces();
        },
        onCancel: () => navigator.pop(),
      ),
    );
  }

}
