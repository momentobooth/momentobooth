import 'package:fluent_ui/fluent_ui.dart';
import 'package:momento_booth/app_localizations.dart';
import 'package:momento_booth/models/app_action.dart';
import 'package:momento_booth/utils/speech_phrases.dart';
import 'package:momento_booth/views/components/dialogs/dialog_actions_mixin.dart';
import 'package:momento_booth/views/components/dialogs/modal_dialog.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

/// Tells guests that their print comes out later: it waits on a stack until a sheet is filled with the photos of other
/// guests.
class PrintCollectedDialog extends StatelessWidget with DialogActionsMixin {

  final VoidCallback onDismiss;

  const PrintCollectedDialog({super.key, required this.onDismiss});

  @override
  String get scopeName => "Print Collected Dialog";

  @override
  List<AppAction> get actions => [
    AppAction(
      name: "continue",
      callback: (_, response) { onDismiss(); response(true, "Continue button pressed"); },
      title: "Continue",
      description: "Close the message that the print comes out later.",
      examples: [...continuePhrasesExamples, ...cancelPhrasesExamples],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    AppLocalizations localizations = AppLocalizations.of(context)!;

    return ModalDialog(
      // The body is a single long text, which would otherwise stretch the dialog to its length.
      width: 600,
      title: localizations.printCollectedDialogTitle,
      body: Text(localizations.printCollectedDialogBody),
      onDismiss: onDismiss,
      autoDismissAfter: ModalDialog.guestInfoAutoDismissAfter,
    );
  }

}

@UseCase(name: 'Print comes later', type: PrintCollectedDialog)
Widget printCollectedDialog(BuildContext context) {
  return PrintCollectedDialog(onDismiss: () {});
}
