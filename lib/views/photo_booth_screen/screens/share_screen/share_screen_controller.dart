import 'dart:async';

import 'package:auto_size_text/auto_size_text.dart';
import 'package:momento_booth/exceptions/printing_exception.dart';
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/photos_manager.dart';
import 'package:momento_booth/managers/printing_manager.dart';
import 'package:momento_booth/managers/sfx_manager.dart';
import 'package:momento_booth/managers/stats_manager.dart';
import 'package:momento_booth/models/app_action.dart';
import 'package:momento_booth/models/app_action_call.dart';
import 'package:momento_booth/models/app_action_example.dart';
import 'package:momento_booth/models/settings.dart';
import 'package:momento_booth/utils/speech_phrases.dart';
import 'package:momento_booth/views/base/printer_status_dialog_mixin.dart';
import 'package:momento_booth/views/base/screen_controller_base.dart';
import 'package:momento_booth/views/components/dialogs/print_collected_dialog.dart';
import 'package:momento_booth/views/components/dialogs/print_dialog.dart';
import 'package:momento_booth/views/components/dialogs/retake_dialog.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/collage_maker_screen/collage_maker_screen.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/multi_capture_screen/multi_capture_screen.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/share_screen/share_screen_view_model.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/single_capture_screen/single_capture_screen.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/start_screen/start_screen.dart';
import 'package:momento_booth/views/with_case_builders.dart';
import 'package:path/path.dart' as path;

class ShareScreenController extends ScreenControllerBase<ShareScreenViewModel> with PrinterStatusDialogMixin<ShareScreenViewModel> {

  AutoSizeGroup actionButtonGroup = AutoSizeGroup(), navigationButtonGroup = AutoSizeGroup();

  @override
  String get scopeName => "Share Screen";

  @override
  List<AppAction> get actions => [
    AppAction(
      name: "retake",
      callback: (_, response) { onClickPrev(); response(true, "Retaking photo"); },
      title: "Retake Photo",
      description: "Open the retake dialog, where a user can choose to delete or keep the current photo.",
      examples: const ["retake", "take again", "try again", "do it again"].map((phrase) => AppActionExample(phrase: phrase)).toList(),
    ),
    if (viewModel.showGetQrButton)
    AppAction(
      name: "share_with_qr_code_dialog",
      callback: (_, response) async { await onClickGetQR(); response(true, "Uploading the picture to get a QR code"); },
      title: "Share with QR Code",
      description: "Upload the photo, generate a QR code and display it in a dialog to share the photo.",
      examples: getQRPhrasesExamples,
    ),
    if (viewModel.showPrintButton && viewModel.printEnabled)
    AppAction(
      name: "open_print_dialog",
      callback: (_, response) { onClickPrint(); response(true, "Opening the print dialog"); },
      title: "Open Print Dialog",
      description: "Open the print dialog where options can be selected and a print job can be submitted.",
      examples: printPhrasesExamples,
    ),
    AppAction(
      name: "continue",
      callback: (_, response) { onClickNext(); response(true, "Continuing to the start screen"); },
      title: "Continue",
      description: "Proceed to the start screen.",
      examples: continuePhrasesExamples,
    ),
  ];

  // Initialization/Deinitialization

  ShareScreenController({
    required super.viewModel,
    required super.contextAccessor,
  }) {
    getIt<SfxManager>().playShareScreenSound();
  }

  void onClickNext() {
    registerActionCall(const AppActionCall(tool: "continue"));
    router.go(StartScreen.defaultRoute);
  }

  void onRetake (bool delete) {
    navigator.pop();
    registerActionCall(AppActionCall(tool: "retake", arguments: {"delete": delete}));
    // The reset function will clear the capture mode, so we need to save it.
    final captureMode = getIt<PhotosManager>().captureMode;
    getIt<PhotosManager>().reset(advance: !delete);
    getIt<StatsManager>().addRetake();
    if (captureMode == CaptureMode.single) {
      router.go(SingleCaptureScreen.defaultRoute);
    } else {
      router.go(MultiCaptureScreen.defaultRoute);
    }
  }

  void onClickPrev() {
    logDebug("Clicked prev");
    if (viewModel.canRetake) {
      showUserDialog(dialog: RetakeDialog(onDelete: () => onRetake(true), onKeep: () => onRetake(false), onCancel: () => navigator.pop() ), barrierDismissible: false);
    } else {
      registerActionCall(const AppActionCall(tool: "back"));
      getIt<StatsManager>().addCollageChange();
      router.go(CollageMakerScreen.defaultRoute);
    }
  }

  Future<void> onClickGetQR() async {
    registerActionCall(const AppActionCall(tool: "share_with_qr_code_dialog"));
    await viewModel.ensureFile();
    if (!contextAccessor.buildContext.mounted) return;
    unawaited(showUserDialog(
      barrierDismissible: false,
      dialog: QrShareDialog(
        file: viewModel.file!,
        onDismiss: () => navigator.pop(),
      ),
      publishActions: false,
    ));
  }

  int successfulPrints = 0;

  void resetPrint() {
    if (!contextAccessor.buildContext.mounted) return;
    viewModel
      ..printText = successfulPrints > 0 ? "${localizations.genericPrintButton} +1" : localizations.genericPrintButton
      ..printEnabled = true;
  }

  void onClickPrint() {
    if (!viewModel.printEnabled) return;
    registerActionCall(const AppActionCall(tool: "open_print_dialog"));
    showUserDialog(
      barrierDismissible: false,
      dialog: PrintDialog(
        isThreePhotoCollage: viewModel.isThreePhotoCollage,
        onPrintPressed: (size, copies) {
          navigator.pop();
          onConfirmPrint(size, copies);
        },
        onCancel: () => navigator.pop(),
      ),
      publishActions: false,
    );
  }

  Future<void> onConfirmPrint(PrintSize size, int copies) async {
    logDebug("Printing photo");

    viewModel
      ..printEnabled = false
      ..printText = localizations.shareScreenPrinting;

    final lastFile = getIt<PhotosManager>().lastPhotoFile;
    String jobName = lastFile != null ? path.basenameWithoutExtension(lastFile.path) : "MomentoBooth Picture";

    bool success = false, partiallyPrinted = false;
    int waitingCopies = 0;
    try {
      waitingCopies = await getIt<PrintingManager>().printPhoto(jobName: jobName, image: getIt<PhotosManager>().outputImage!, size: size, copies: copies);
      success = true;
    } catch (e) {
      logError("Failed to print photo: $e");
      partiallyPrinted = e is PrintingException && e.sentSheets > 0;
    }

    successfulPrints += success ? copies : 0;
    if (!success) {
      unawaited(showUserDialog(dialog: PrintingErrorDialog(partiallyPrinted: partiallyPrinted), barrierDismissible: true));
    } else if (waitingCopies > 0) {
      unawaited(showUserDialog(dialog: const PrintCollectedDialog(), barrierDismissible: true));
    }
    resetPrint();

    await checkPrintersAndShowWarnings();
  }

}
