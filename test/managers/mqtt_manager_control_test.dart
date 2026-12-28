import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobx/mobx.dart';
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/action_manager.dart';
import 'package:momento_booth/managers/mqtt_manager.dart';
import 'package:momento_booth/managers/notifications_manager.dart';
import 'package:momento_booth/managers/stats_manager.dart';
import 'package:momento_booth/models/app_action.dart';
import 'package:momento_booth/models/app_action_call.dart';
import 'package:momento_booth/models/stats.dart';
import 'package:momento_booth/models/subsystem_status.dart';
import 'package:momento_booth/repositories/secrets/secrets_repository.dart';
import 'package:momento_booth/utils/environment_info.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../helpers/fake_mqtt_broker.dart';
import '../helpers/fakes.dart';

class _FakeStatsManager implements StatsManager {

  @override
  Stats get stats => const Stats();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

}

class _FakeSecretsRepository extends SecretsRepository {

  @override
  Future<String?> getSecret(String key) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

}

Future<void> _waitUntil(bool Function() condition, String description) async {
  final stopwatch = Stopwatch()..start();
  while (!condition()) {
    if (stopwatch.elapsed > const Duration(seconds: 5)) fail("Timed out waiting until $description");
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {

  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeMqttBroker broker;
  late FakeSettingsManager settings;
  late ActionManager actions;

  setUpAll(() {
    packageInfo = PackageInfo(appName: "MomentoBooth", packageName: "momento_booth", version: "0.0.0", buildNumber: "0");
  });

  setUp(() async {
    broker = await FakeMqttBroker.start();
    (:settings, :actions) = registerActionDependencies();
    getIt
      ..registerSingleton<StatsManager>(_FakeStatsManager())
      ..registerSingleton<SecretsRepository>(_FakeSecretsRepository())
      ..registerSingleton<NotificationsManager>(NotificationsManager());
    settings.settings = settings.settings.copyWith.mqttIntegration(
      enable: true,
      host: "127.0.0.1",
      port: broker.port,
      rootTopic: "booth",
      enableHomeAssistantDiscovery: true,
      homeAssistantComponentId: "test",
    );
    actions.pushActions(() => [
      AppAction(name: "continue", title: "", description: "", callback: (_, response) => response(true, "done")),
    ], "Screen", Object());
  });

  tearDown(() async {
    // Disconnects the client, so it does not try to reconnect.
    settings.settings = settings.settings.copyWith.mqttIntegration(enable: false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await broker.stop();
    await getIt.reset();
  });

  Future<MqttManager> connect() async {
    final manager = MqttManager()..initialize();
    await _waitUntil(() => broker.payloadsOf("booth/app_build").isNotEmpty, "the client published its state");
    return manager;
  }

  List<bool> results() => [
    for (final result in broker.payloadsOf("booth/actions/execute/result")) (jsonDecode(result) as Map)["success"] as bool,
  ];

  test('publishes the call history that is registered after connecting', () async {
    await connect();

    actions.registerActionCall(const AppActionCall(tool: "back"));

    await _waitUntil(() => broker.payloadsOf("booth/actions/call_history").last.contains('"back"'), "the history is published");
  });

  test('publishes text as UTF-8', () async {
    await connect();

    actions.pushActions(() => [
      AppAction(name: "set_language", title: "Français 🇫🇷", description: "", callback: (_, _) {}),
    ], "Dialog", Object());

    await _waitUntil(() => broker.payloadsOf("booth/actions/list").last.contains("Français 🇫🇷"), "the actions are published");
  });

  test('publishes everything again after the connection was lost', () async {
    final manager = await connect();
    await _waitUntil(() => broker.subscriptions.length == 3, "the client subscribed");
    final states = <SubsystemStatus>[];
    bool publishedWhileReconnecting = false;
    final dispose = autorun((_) {
      states.add(manager.subsystemStatus);
      // The booth stays in use while the client reconnects, which it starts right after this.
      if (states.last is SubsystemStatusBusy) {
        scheduleMicrotask(() {
          publishedWhileReconnecting = true;
          expect(manager.publishScreen, returnsNormally);
        });
      }
    });
    broker.published.clear();

    broker.dropConnection();
    // Changes made in the meantime are followed as well.
    settings.settings = settings.settings.copyWith.control(enable: false);

    await _waitUntil(() => broker.payloadsOf("booth/app_build").isNotEmpty, "the client published its state again");
    await _waitUntil(() => broker.subscriptions.length == 1, "the client stopped listening for actions");
    dispose();
    expect(states.whereType<SubsystemStatusBusy>(), isNotEmpty);
    expect(states.last, isA<SubsystemStatusOk>());
    expect(publishedWhileReconnecting, isTrue);
  });

  test('answers every action, valid or not', () async {
    await connect();
    await _waitUntil(() => broker.subscriptions.contains("booth/actions/execute"), "the client listens for actions");

    broker
      ..send("booth/actions/execute", '{"tool": "continue"}')
      ..send("booth/actions/execute", 'continue')
      ..send("booth/actions/execute", '{"tool": "unknown"}')
      ..send("booth/actions/execute", '{"arguments": {}}')
      ..send("booth/actions/execute", '12');

    await _waitUntil(() => results().length == 5, "every action is answered");
    expect(results(), [true, true, false, false, false]);
  });

  test('follows the control setting while connected', () async {
    const selectTopic = "homeassistant/select/test/actions/config";
    settings.settings = settings.settings.copyWith.control(enable: false);
    await connect();
    await _waitUntil(() => broker.subscriptions.contains("booth/update_settings"), "the client subscribed");
    expect(broker.subscriptions, {"booth/update_settings"});
    expect(broker.payloadsOf("booth/actions/list"), everyElement(isEmpty));

    settings.settings = settings.settings.copyWith.control(enable: true);
    await _waitUntil(() => broker.subscriptions.length == 3, "the client listens for actions and notifications");
    await _waitUntil(() => broker.payloadsOf("booth/actions/list").last.contains("continue"), "the actions are published");
    expect(broker.payloadsOf(selectTopic).last, contains("continue"));

    settings.settings = settings.settings.copyWith.control(enable: false);
    await _waitUntil(() => broker.subscriptions.length == 1, "the client stopped listening");
    await _waitUntil(() => broker.payloadsOf(selectTopic).last.isEmpty, "the actions are removed from Home Assistant");
    expect(broker.payloadsOf("booth/actions/list").last, isEmpty);
  });

  test('tells that the booth no longer listens when the connection ends', () async {
    await connect();
    await _waitUntil(() => broker.payloadsOf("booth/actions/listening").lastOrNull == "true", "the booth listens");
    broker.dropConnection();
    await _waitUntil(() => broker.payloadsOf("booth/actions/listening").contains("false"), "a lost connection is reported");
    await _waitUntil(() => broker.payloadsOf("booth/actions/listening").last == "true", "the booth listens again");

    settings.settings = settings.settings.copyWith.mqttIntegration(enable: false);
    await _waitUntil(() => broker.payloadsOf("booth/actions/listening").last == "false", "turning off MQTT is reported");
  });

  test('settings from MQTT cannot turn on control', () async {
    settings.settings = settings.settings.copyWith.control(enable: false);
    await connect();
    await _waitUntil(() => broker.subscriptions.contains("booth/update_settings"), "the client subscribed");

    broker.send("booth/update_settings", jsonEncode(settings.settings.copyWith(captureDelaySeconds: 9).copyWith.control(enable: true)));

    await _waitUntil(() => settings.settings.captureDelaySeconds == 9, "the settings are updated");
    expect(settings.settings.control.enable, isFalse);
  });

  test('a notification comes through after someone touched the screen', () async {
    await connect();
    await _waitUntil(() => broker.subscriptions.contains("booth/notify"), "the client listens for notifications");
    actions.registerPhysicalAction();

    broker.send("booth/notify", "Dinner is served");

    await _waitUntil(() => getIt<NotificationsManager>().notification == "Dinner is served", "the notification is shown");
  });

}
