import 'dart:async';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobx/mobx.dart';
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/action_manager.dart';
import 'package:momento_booth/models/app_action.dart';
import 'package:momento_booth/models/app_action_response.dart';

import '../helpers/fakes.dart';

AppAction _action(String name, [Function(Map<String, dynamic>, Function(bool, String))? callback]) => AppAction(
  name: name,
  title: name,
  description: name,
  callback: callback ?? (_, response) => response(true, "$name done"),
);

/// Has actions for as long as it is on the stack, like the controllers of the real screens.
class _Screen extends StatefulWidget {

  final String name;
  final List<AppAction> actions;

  const _Screen({super.key, required this.name, required this.actions});

  @override
  State<_Screen> createState() => _ScreenState();

}

class _ScreenState extends State<_Screen> {

  @override
  void initState() {
    super.initState();
    getIt<ActionManager>().pushActions(() => widget.actions, widget.name, this);
  }

  @override
  void dispose() {
    getIt<ActionManager>().pop(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(widget.name);

}

void main() {

  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSettingsManager settings;
  late ActionManager manager;
  late List<AppActionResponse> responses;
  late ReactionDisposer disposeResponses;

  setUp(() {
    (:settings, actions: manager) = registerActionDependencies();
    responses = [];
    disposeResponses = autorun((_) {
      if (manager.lastResponse case final response?) responses.add(response);
    });
  });

  tearDown(() async {
    disposeResponses();
    await getIt.reset();
  });

  test('executes an action of the current scope', () async {
    manager.pushActions(() => [_action("continue")], "Screen", Object());

    await manager.callAction("continue");

    expect(responses, [const AppActionResponse(success: true, message: "continue done")]);
    expect(manager.lastRemoteActionAt, isNotNull);
  });

  test('reports two actions in a row with the same result', () async {
    manager.pushActions(() => [_action("continue")], "Screen", Object());

    await manager.callAction("continue");
    await manager.callAction("continue");

    expect(responses, hasLength(2));
  });

  test('answers calls that it does not execute', () async {
    manager.pushActions(() => [_action("continue")], "Screen", Object());

    await manager.callAction("unknown");
    expect(responses.last.success, isFalse);
    expect(responses.last.message, contains("not available"));

    settings.settings = settings.settings.copyWith.control(enable: false);
    await manager.callAction("continue");
    expect(responses, hasLength(2));
    expect(responses.last.message, contains("disabled"));
    expect(manager.lastRemoteActionAt, isNull);
  });

  test('refuses actions shortly after someone touched the screen', () async {
    settings.settings = settings.settings.copyWith.control(controlDisableDurationMsAfterTouch: 20);
    manager
      ..pushActions(() => [_action("continue")], "Screen", Object())
      ..registerPhysicalAction();

    await manager.callAction("continue");
    expect(responses.single.success, isFalse);

    await Future.delayed(const Duration(milliseconds: 60));
    await manager.callAction("continue");
    expect(responses.last.success, isTrue);
  });

  test('reports actions that throw, also after an await', () async {
    manager.pushActions(() => [
      _action("throws", (_, _) => throw StateError("broken")),
      _action("throws_later", (_, _) async {
        await Future<void>.delayed(Duration.zero);
        throw StateError("broken");
      }),
    ], "Screen", Object());

    await manager.callAction("throws");
    await manager.callAction("throws_later");

    expect(responses.map((response) => response.success), [false, false]);
  });

  group('calls in the same burst', () {
    Widget screen(String name, List<AppAction> actions) => _Screen(key: ValueKey(name), name: name, actions: actions);

    testWidgets('a repeated call does not open the same screen twice', (tester) async {
      late final GoRouter router;
      int opened = 0;
      router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, _) => screen("Navigation Screen", [
          _action("gallery", (_, response) {
            opened++;
            unawaited(router.push('/gallery'));
            response(true, "Opening gallery");
          }),
        ])),
        GoRoute(path: '/gallery', builder: (_, _) => screen("Gallery Screen", [_action("back")])),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(FluentApp.router(routerConfig: router));

      unawaited(manager.callAction("gallery"));
      unawaited(manager.callAction("gallery"));
      unawaited(manager.callAction("back"));
      await tester.pumpAndSettle();

      expect(opened, 1);
      expect(manager.currentScopes, ["Navigation Screen", "Gallery Screen"]);
      expect(responses.map((response) => response.success), [true, false, true]);
    });

    testWidgets('are answered in order, also when one is invalid or takes long', (tester) async {
      final printed = Completer<void>();
      manager.pushActions(() => [_action("print", (_, _) => printed.future), _action("continue")], "Screen", Object());

      unawaited(manager.callAction("print"));
      unawaited(manager.callAction("continue"));
      unawaited(manager.refuseAction("invalid"));
      unawaited(manager.callAction("continue"));
      await tester.pumpAndSettle();

      expect(responses.map((response) => response.message), ["continue done", "invalid", "continue done"]);
      printed.complete();
    });

    // The frame of the test is never drawn, like in a minimized window.
    test('are executed when the screen is not updated', () async {
      manager.pushActions(() => [_action("continue")], "Screen", Object());

      await Future.wait([manager.callAction("continue"), manager.callAction("continue")]);

      expect(responses, hasLength(2));
    });
  });

  test('actions follow the state they depend on', () {
    final printEnabled = Observable(true);
    manager.pushActions(() => [if (printEnabled.value) _action("print")], "Screen", Object());
    final seen = <List<String>>[];
    final dispose = autorun((_) => seen.add(manager.current.map((action) => action.name).toList()));

    runInAction(() => printEnabled.value = false);
    dispose();

    expect(seen, [["print"], <String>[]]);
  });

  test('updating the actions of a scope keeps its position', () {
    final screen = Object();
    manager
      ..pushActions(() => [], "Screen", screen)
      ..pushActions(() => [], "Dialog", Object())
      ..pushActions(() => [_action("back")], "Screen", screen);

    expect(manager.currentScopes, ["Screen", "Dialog"]);
  });

}
