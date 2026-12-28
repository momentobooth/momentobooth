import 'package:flutter/widgets.dart';
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/action_manager.dart';
import 'package:momento_booth/models/app_action.dart';

/// Gives a dialog a scope with actions in the control API while it is open. Mix this into the dialog widget.
///
/// When the actions depend on the state of the dialog, override only [scopeName] here, and mix [DialogStateActionsMixin]
/// into the state.
mixin DialogActionsMixin on Widget {

  List<AppAction> get actions => const [];
  String get scopeName => "User Dialog";

}

/// Provides the actions of a dialog that depend on its state. The dialog itself needs [DialogActionsMixin].
mixin DialogStateActionsMixin<T extends StatefulWidget> on State<T> {

  DialogActionScope? _scope;

  List<AppAction> get actions;

  @override
  void initState() {
    super.initState();
    _scope = context.getInheritedWidgetOfExactType<DialogActionScopeProvider>()?.scope;
    updateActions();
  }

  /// Call this when state changed that the [actions] depend on.
  void updateActions() => _scope?.update(() => actions);

}

/// The scope of an open dialog in the control API. It exists before the dialog is built, and ends when the dialog closes
/// rather than after its closing animation. The actions of the screen below, or of a dialog that is already closed, can
/// therefore not be executed in the meantime.
class DialogActionScope {

  final Object _token = Object();
  final String name;
  bool _isOpen = true;

  DialogActionScope(this.name, List<AppAction> Function() getActions) {
    update(getActions);
  }

  /// Has no effect after [close], as a dialog can still change during its closing animation.
  void update(List<AppAction> Function() getActions) {
    if (!_isOpen) return;
    getIt<ActionManager>().pushActions(getActions, name, _token);
  }

  void close() {
    if (!_isOpen) return;
    _isOpen = false;
    getIt<ActionManager>().pop(_token);
  }

}

/// Hands the scope to a dialog that uses [DialogStateActionsMixin].
class DialogActionScopeProvider extends InheritedWidget {

  final DialogActionScope scope;

  const DialogActionScopeProvider({super.key, required this.scope, required super.child});

  @override
  bool updateShouldNotify(DialogActionScopeProvider oldWidget) => false;

}
