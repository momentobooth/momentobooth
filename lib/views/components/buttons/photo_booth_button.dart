import 'package:fluent_ui/fluent_ui.dart';

/// A button in the booth's style. Dialogs use this to offer their buttons as remote actions.
abstract interface class PhotoBoothButton {

  String get title;
  IconData? get icon;
  VoidCallback? get onPressed;

}
