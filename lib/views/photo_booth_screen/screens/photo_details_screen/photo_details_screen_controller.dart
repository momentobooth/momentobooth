import 'dart:async';

import 'package:auto_size_text/auto_size_text.dart';
import 'package:momento_booth/exceptions/printing_exception.dart';
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/printing_manager.dart';
import 'package:momento_booth/models/app_action.dart';
import 'package:momento_booth/models/app_action_call.dart';
import 'package:momento_booth/models/settings.dart';
import 'package:momento_booth/utils/speech_phrases.dart';
import 'package:momento_booth/views/base/screen_controller_base.dart';
import 'package:momento_booth/views/components/dialogs/print_collected_dialog.dart';
import 'package:momento_booth/views/components/dialogs/print_dialog.dart';
import 'package:momento_booth/views/components/dialogs/printing_error_dialog.dart';
import 'package:momento_booth/views/components/dialogs/qr_share_dialog.dart';
import 'package:momento_booth/views/photo_booth_screen/screens/photo_details_screen/photo_details_screen_view_model.dart';
import 'package:path/path.dart' as path;

class PhotoDetailsScreenController extends ScreenControllerBase<PhotoDetailsScreenViewModel> {

  AutoSizeGroup actionButtonGroup = AutoSizeGroup();

  @override
  String get scopeName => "Photo Details Screen";

  @override
  List<AppAction> get actions => [
    AppAction(
      name: "back",
      callback: (_, response) { onClickPrev(); response(true, "Back button pressed"); },
      title: "Back",
      description: "Return to the gallery screen.",
      examples: backPhrasesExamples
    ),
    if (viewModel.showGetQrButton)
    AppAction(
      name: "share_with_qr_code_dialog",
      callback: (_, response) { onClickGetQR(); response(true, "Uploading the picture to get a QR code"); },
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
  ];

  // Initialization/Deinitialization

  PhotoDetailsScreenController({
    required super.viewModel,
    required super.contextAccessor,
  });

  void onClickPrev() {
    registerActionCall(const AppActionCall(tool: "back"));
    router.pop();
    // The screen stays around during its closing animation, but its actions no longer apply.
    popActions();
  }

  void onClickGetQR() {
    registerActionCall(const AppActionCall(tool: "share_with_qr_code_dialog"));
    if (viewModel.file == null) {
      logError("File is null when trying to get QR code");
      return;
    }
    showUserDialog(
      barrierDismissible: false,
      dialog: QrShareDialog(
        file: viewModel.file!,
        onDismiss: () => navigator.pop(),
      ),
    );
  }

  int successfulPrints = 0;

  void resetPrint() {
    if (!contextAccessor.buildContext.mounted) return;
    viewModel
      ..printText = successfulPrints > 0 ? "${localizations.genericPrintButton} ↺" : localizations.genericPrintButton
      ..printEnabled = true;
  }

  Future<void> onClickPrint() async {
    if (!viewModel.printEnabled) return;
    registerActionCall(const AppActionCall(tool: "open_print_dialog"));
    await showUserDialog(
      barrierDismissible: false,
      dialog: PrintDialog(
        isThreePhotoCollage: viewModel.isThreePhotoCollage ?? false,
        onPrintPressed: (size, copies) {
          navigator.pop();
          onConfirmPrint(size, copies);
        },
        onCancel: () => navigator.pop(),
      ),
    );
  }

  Future<void> onConfirmPrint(PrintSize size, int copies) async {
    logDebug("Printing photo");

    viewModel
      ..printEnabled = false
      ..printText = localizations.photoDetailsScreenPrinting;

    String jobName = viewModel.file != null ? path.basenameWithoutExtension(viewModel.file!.path) : "MomentoBooth Reprint";

    bool success = false, partiallyPrinted = false;
    int waitingCopies = 0;
    try {
      waitingCopies = await getIt<PrintingManager>().printPhoto(jobName: jobName, image: await viewModel.file!.readAsBytes(), size: size, copies: copies);
      success = true;
    } catch (e, s) {
      logError("Failed to print photo", e, s);
      partiallyPrinted = e is PrintingException && e.sentSheets > 0;
    }

    successfulPrints += success ? copies : 0;
    if (!success) {
      unawaited(showUserDialog(dialog: PrintingErrorDialog(partiallyPrinted: partiallyPrinted, onDismiss: () => navigator.pop()), barrierDismissible: true));
    } else if (waitingCopies > 0) {
      unawaited(showUserDialog(dialog: PrintCollectedDialog(onDismiss: () => navigator.pop()), barrierDismissible: true));
    }
    resetPrint();
  }

}
