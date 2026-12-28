import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/scheduler.dart';
import 'package:mobx/mobx.dart';
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/_all.dart';
import 'package:momento_booth/models/app_action.dart';
import 'package:momento_booth/models/app_action_call.dart';
import 'package:momento_booth/models/app_action_response.dart';
import 'package:momento_booth/models/subsystem.dart';
import 'package:momento_booth/utils/logger.dart';

part 'action_manager.g.dart';

class ActionManager = ActionManagerBase with _$ActionManager;

abstract class ActionManagerBase extends Subsystem with Store, Logger {

  @override
  String subsystemName = "Action manager";

  @readonly
  ObservableList<_Entry> _stack = ObservableList();
  @readonly
  ObservableMap<DateTime, AppActionCall> _actionHistory = ObservableMap();
  @readonly
  bool _blockWithPhysicalInteraction = false;

  /// When an external application last executed an action, which counts as activity of the guest.
  @readonly
  DateTime? _lastRemoteActionAt;

  // Never equal to the previous value, so two actions in a row with the same result are both reported.
  final Observable<AppActionResponse?> _lastResponse = Observable(null, equals: (_, _) => false);
  AppActionResponse? get lastResponse => _lastResponse.value;

  /// Whether the system should currently be listening for actions based on whether there are any actions available and whether there has been recent physical interaction.
  bool get listeningForActions => allowControl && !_blockWithPhysicalInteraction && current.isNotEmpty;

  /// The actions of the current scope, determined on every read, so they follow the settings and state they depend on.
  List<AppAction> get current => _stack.isEmpty ? const [] : _stack.last.getActions();
  List<String> get currentScopes => _stack.isEmpty ? const [] : _stack.map((e) => e.scopeName).toList();

  bool get allowControl => getIt<SettingsManager>().settings.control.enable;

  Timer? _actionListeningTimer;

  /// Frames are not drawn while the window is minimized, so waiting for one needs a limit.
  static const _maxFrameWait = Duration(milliseconds: 250);

  /// Completes when the screen shows the result of the last action call, null when it already does.
  Completer<void>? _screenUpdate;

  // ////////////// //
  // Initialization //
  // ////////////// //

  @override
  void initialize() {
    publish();
  }

  // /////// //
  // Methods //
  // /////// //

  /// Registers that a physical action has been performed, which will disable listening for new actions for a short period of time
  /// to prevent the software from doing things the user doesn't want it to do while they are interacting with the photobooth.
  /// This should be called whenever the user performs a physical action, such as tapping the screen or pressing a key.
  void registerPhysicalAction() {
    _blockWithPhysicalInteraction = true;
    _actionListeningTimer?.cancel();
    _actionListeningTimer = Timer(Duration(milliseconds: getIt<SettingsManager>().settings.control.controlDisableDurationMsAfterTouch), () {
      _blockWithPhysicalInteraction = false;
    });
  }

  void registerActionCall(AppActionCall call, {bool overwriteSameName = false}) {
    final lastEntry = _actionHistory.entries.lastOrNull;
    if (lastEntry != null && lastEntry.value.tool == call.tool && overwriteSameName) {
      logInfo("Overwriting previous action call for tool ${call.tool} with arguments ${lastEntry.value.arguments} by ${call.arguments}");
      _actionHistory.remove(lastEntry.key);
    }
    _actionHistory[DateTime.now()] = call;
    final retentionLength = getIt<SettingsManager>().settings.control.controlHistoryDurationSeconds;
    _actionHistory.removeWhere((key, value) => key.isBefore(DateTime.now().subtract(Duration(seconds: retentionLength))));
    logInfo("Registered action call for tool ${call.tool} with arguments ${call.arguments}. Action history now contains ${_actionHistory.length} entries.");
  }

  /// Adds the scope of [token], or updates it when it was already added. [getActions] is read again when an observable it
  /// uses changes. For actions that depend on other state, push them again after a change.
  void pushActions(List<AppAction> Function() getActions, String scopeName, Object token) {
    final entry = _Entry(token, scopeName, getActions);
    final index = _stack.indexWhere((entry) => entry.token == token);
    if (index == -1) {
      _stack.add(entry);
    } else {
      _stack[index] = entry;
    }
    publish();
  }

  void pop(Object token) {
    if (_stack.isNotEmpty) {
      _stack.removeWhere((entry) => entry.token == token);
      publish();
    } else {
      logWarning("Tried to pop from an empty action stack");
    }
  }

  void publish() {
    // Publishing handled automatically by the MQTT manager.
    logInfo("Stack of length ${_stack.length} contains ${current.length} actions: ${current.map((a) => a.name).join(", ")}");
  }

  void setResponseForAction(bool success, String message) {
    // Publishing handled automatically by the MQTT manager.
    final response = AppActionResponse(success: success, message: message);
    runInAction(() => _lastResponse.value = response);
    logInfo("Setting response for most recent action call to $response");
  }

  /// Reports an action call that cannot be executed, so the external application does not wait for a result.
  Future<void> refuseAction(String reason) => _enqueue(() async => _refuse(reason));

  Future<void> callAction(String actionName, {Map<String, dynamic> parameters = const {}}) {
    return _enqueue(() => _executeAction(actionName, parameters));
  }

  /// Handles a call once the screen shows the result of the previous one. Otherwise, a call that is received right after
  /// another one would still find the actions of the screen that is being left.
  Future<void> _enqueue(Future<void> Function() handleCall) async {
    final previousScreenUpdate = _screenUpdate;
    final screenUpdate = _screenUpdate = Completer<void>();
    if (previousScreenUpdate != null) await previousScreenUpdate.future;

    // The next call only waits for the screen and not for the action itself, which can take long.
    final handled = handleCall();
    unawaited(SchedulerBinding.instance.endOfFrame.timeout(_maxFrameWait, onTimeout: () {}).then((_) {
      if (_screenUpdate == screenUpdate) _screenUpdate = null;
      screenUpdate.complete();
    }));
    await handled;
  }

  void _refuse(String reason) {
    logWarning("Action call refused: $reason");
    setResponseForAction(false, reason);
  }

  Future<void> _executeAction(String actionName, Map<String, dynamic> parameters) async {
    if (!allowControl) return _refuse("Cannot execute '$actionName': control is disabled in the settings");
    if (_blockWithPhysicalInteraction) return _refuse("Cannot execute '$actionName': someone is using the screen");

    AppAction? action = current.firstWhereOrNull((a) => a.name == actionName);
    if (action == null) return _refuse("Action '$actionName' is not available right now");

    logInfo("Calling action $actionName ${parameters.isNotEmpty ? "with parameters $parameters" : "without parameters"}");
    _lastRemoteActionAt = DateTime.now();
    try {
      await action.callback(parameters, setResponseForAction);
    } catch (e, s) {
      logError("Action $actionName failed", e, s);
      setResponseForAction(false, "Action '$actionName' failed");
    }
  }

}

class _Entry {
  final Object token;
  final String scopeName;
  final List<AppAction> Function() getActions;

  _Entry(this.token, this.scopeName, this.getActions);
}
