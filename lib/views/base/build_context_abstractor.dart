import 'package:fluent_ui/fluent_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:momento_booth/app_localizations.dart';
import 'package:momento_booth/extensions/build_context_extension.dart';
import 'package:momento_booth/views/base/build_context_accessor.dart';
import 'package:momento_booth/views/base/photo_booth_dialog_page.dart';
import 'package:momento_booth/views/components/dialogs/dialog_actions_mixin.dart';
import 'package:momento_booth/views/photo_booth_screen/theme/photo_booth_theme.dart';

/// This mixin makes several objects (that normally needs to be accessed using [BuildContext]) easier accessible from screen view models and controllers.
mixin BuildContextAbstractor {

  BuildContextAccessor get contextAccessor;
  BuildContext get _context => contextAccessor.buildContext;

  PhotoBoothTheme get theme => _context.theme;
  GoRouter get router => _context.router;

  NavigatorState get navigator => _context.navigator;
  NavigatorState get rootNavigator => _context.rootNavigator;

  AppLocalizations get localizations => AppLocalizations.of(_context)!;

  /// Launches the given dialog widget as a dialog, and returns the result by the route `pop`.
  /// While it is open, the control API offers the actions of the dialog, see [DialogActionsMixin].
  Future<T?> showUserDialog<T extends Object?>({required Widget dialog, required bool barrierDismissible}) async {
    final scope = switch (dialog) {
      final DialogActionsMixin dialog => DialogActionScope(dialog.scopeName, () => dialog.actions),
      _ => DialogActionScope("User Dialog", () => const []),
    };
    return await navigator.push<T>(PhotoBoothDialogPage<T>(
      onClosed: scope.close,
      child: DialogActionScopeProvider(
        scope: scope,
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Center(child: dialog),
        ),
      ),
      barrierDismissible: barrierDismissible,
    ).createRoute());
  }

}
