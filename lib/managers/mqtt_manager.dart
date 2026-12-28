import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_casing/dart_casing.dart';
import 'package:intl/intl.dart';
import 'package:mobx/mobx.dart';
import 'package:momento_booth/exceptions/mqtt_exception.dart';
import 'package:momento_booth/main.dart';
import 'package:momento_booth/managers/action_manager.dart';
import 'package:momento_booth/managers/notifications_manager.dart';
import 'package:momento_booth/managers/settings_manager.dart';
import 'package:momento_booth/managers/stats_manager.dart';
import 'package:momento_booth/models/_all.dart';
import 'package:momento_booth/models/home_assistant/home_assistant_discovery_payload.dart';
import 'package:momento_booth/models/subsystem.dart';
import 'package:momento_booth/repositories/secrets/secrets_repository.dart';
import 'package:momento_booth/utils/environment_info.dart';
import 'package:momento_booth/utils/logger.dart';
import 'package:mqtt5_client/mqtt5_client.dart';
import 'package:mqtt5_client/mqtt5_server_client.dart';
import 'package:synchronized/synchronized.dart';

part 'mqtt_manager.g.dart';

class MqttManager = MqttManagerBase with _$MqttManager;

/// Class containing global state for photos in the app
abstract class MqttManagerBase extends Subsystem with Store, Logger {

  @override
  String subsystemName = "MQTT client";

  final Lock _updateMqttClientInstanceLock = Lock();

  MqttIntegrationSettings? _currentSettings;
  MqttServerClient? _client;

  static const _listeningTopic = "actions/listening";

  Map<String, dynamic> _lastPublishedStats = {};
  String _lastPublishedRoute = "";
  CaptureState _lastPublishedCaptureState = CaptureState.idle;
  Settings get _settings => getIt<SettingsManager>().settings;
  bool get allowControl => _settings.control.enable;

  String get rootTopic => getIt<SettingsManager>().settings.mqttIntegration.rootTopic;

  @readonly
  ConnectionState _connectionState = ConnectionState.disconnected;

  // //////////////////////////////////// //
  // Initialization and client management //
  // //////////////////////////////////// //

  @override
  void initialize() {
    // Respond to settings changes
    autorun((_) {
      MqttIntegrationSettings newMqttSettings = getIt<SettingsManager>().settings.mqttIntegration;
      _updateMqttClientInstanceLock.synchronized(() async {
        await _recreateClient(newMqttSettings, false);
      });
    });

    // Publish stats
    autorun((_) {
      Stats stats = getIt<StatsManager>().stats;
      if (_client != null) _publishStats(stats);
    });

    // Publish actions
    autorun((_) {
      List<AppAction> actions = getIt<ActionManager>().current;
      List<String> scopes = getIt<ActionManager>().currentScopes;
      if (_client != null) _publishActions(actions, scopes);
    });
    autorun((_) {
      // Copied to read the entries. Otherwise MobX does not track them while the client is not connected yet.
      Map<DateTime, AppActionCall> actionCalls = Map.of(getIt<ActionManager>().actionHistory);
      if (_client != null) _publishActionCallHistory(actionCalls);
    });
    autorun((_) {
      bool isListening = getIt<ActionManager>().listeningForActions;
      if (_client != null) _publishListeningState(isListening);
    });
    autorun((_) {
      AppActionResponse? lastResponse = getIt<ActionManager>().lastResponse;
      if (_client != null) _publishLastResponse(lastResponse);
    });

    // Follow the control setting while connected
    reaction((_) => allowControl, (_) {
      // While reconnecting, this happens as soon as the connection is back.
      if (_client == null || _connectionState != ConnectionState.connected) return;
      _updateControlSubscriptions();
      _publishControlState();
    });
  }

  void notifyPasswordChanged() {
    _updateMqttClientInstanceLock.synchronized(() async {
      MqttIntegrationSettings mqttSettings = getIt<SettingsManager>().settings.mqttIntegration;
      await _recreateClient(mqttSettings, true);
    });
  }

  Future<void> _recreateClient(MqttIntegrationSettings newSettings, bool passwordIsUpdated) async {
    if (newSettings == _currentSettings && !passwordIsUpdated) return;

    _client?.disconnect();
    _client = null;
    _connectionState = ConnectionState.disconnected;

    if (newSettings.enable) {
      _connectionState = ConnectionState.connecting;
      MqttServerClient client = MqttServerClient.withPort(newSettings.host, newSettings.clientId, newSettings.port)
        ..useWebSocket = newSettings.useWebSocket
        ..secure = newSettings.secure
        ..autoReconnect = true
        // The broker publishes this when the app closes, crashes or loses its connection. Otherwise the retained state
        // would keep telling that the booth listens.
        ..connectionMessage = (MqttConnectMessage()
          ..withClientIdentifier(newSettings.clientId)
          ..startClean()
          ..will()
          ..withWillQos(MqttQos.atMostOnce)
          ..withWillRetain()
          ..withWillTopic("${newSettings.rootTopic}/$_listeningTopic")
          ..withWillPayload((MqttPayloadBuilder()..addUTF8String("false")).payload!))
        ..disconnectMessage = MqttDisconnectMessage().withReasonCode(MqttDisconnectReasonCode.disconnectWithWillMessage)
        // The client only takes these over when it connects, so they have to be set before.
        ..onAutoReconnect = (() {
          _connectionState = ConnectionState.connecting;
          reportSubsystemBusy(message: 'Connecting to MQTT server');
          logWarning("Reconnecting to MQTT server");
        })
        ..onAutoReconnected = (() {
          _connectionState = ConnectionState.connected;
          reportSubsystemOk();
          logInfo("Reconnected to MQTT server");
          _forcePublishAll();
          // The client restores its subscriptions right after this callback, so follow the control setting after that.
          Timer.run(_updateControlSubscriptions);
        });

      if (!newSettings.verifyCertificate) {
        client.onBadCertificate = (certificate) => true;
      }

      try {
        reportSubsystemBusy(message: 'Connecting to MQTT server');
        String password = await getIt<SecretsRepository>().getSecret(mqttPasswordSecretKey) ?? "";
        MqttConnectionStatus? result = await client.connect(newSettings.username, password);
        if (result?.state != MqttConnectionState.connected) {
          throw MqttException("Failed to connect to MQTT server: ${result?.reasonCode} ${result?.reasonString}");
        }

        logInfo("Connected to MQTT server");
        _client = client
          ..onDisconnected = (() {
            _connectionState = ConnectionState.disconnected;
            String errorDescription = "Disconnected from MQTT server";
            reportSubsystemError(message: errorDescription);
            logError("Disconnected from MQTT server");
          });

        _connectionState = ConnectionState.connected;
        reportSubsystemOk();
        _forcePublishAll();
        _createSubscriptions();
      } catch (e, s) {
        String errorDescription = "Failed to connect to MQTT server";
        reportSubsystemError(message: errorDescription, exception: e.toString());
        logError(errorDescription, e, s);
      }
    } else {
      reportSubsystemDisabled();
    }

    _currentSettings = newSettings;
  }

  // /////////////// //
  // Publish methods //
  // /////////////// //

  void _publish(String topic, String message, {bool retain = false}) {
    // The client throws when it is not connected. Everything is published again after reconnecting.
    if (_client == null || _connectionState != ConnectionState.connected) return;

    _client!.publishMessage(
      '$rootTopic/$topic',
      MqttQos.atMostOnce,
      (MqttPayloadBuilder()..addUTF8String(message)).payload!,
      retain: retain,
    );
  }

  void _forcePublishAll() {
    _publishStats(getIt<StatsManager>().stats, true);
    _publishControlState();
    publishScreen();
    publishCaptureState();
    publishSettings();
    _publishAppVersion();
    publishHomeAssistantDiscoveryTopics();
  }

  void _publishStats(Stats stats, [bool force = false]) {
    for (MapEntry<String, dynamic> statsEntry in stats.toJson().entries) {
      if (force || !_lastPublishedStats.containsKey(statsEntry.key) || _lastPublishedStats[statsEntry.key] != statsEntry.value) {
        String statsKeySnakeCase = Casing.snakeCase(statsEntry.key);
        _publish("stats/$statsKeySnakeCase", statsEntry.value.toString(), retain: true);
      }
    }
    _lastPublishedStats = stats.toJson();
  }

  void publishScreen([String? routeName]) {
    if (routeName != null) _lastPublishedRoute = routeName;
    _publish("current_screen", _lastPublishedRoute);
  }

  void publishCaptureState([CaptureState? captureState]) {
    if (captureState != null) _lastPublishedCaptureState = captureState;
    _publish("capture_state", _lastPublishedCaptureState.mqttValue);
  }

  void publishSettings([Settings? settings]) {
    _publish(
      "running_settings",
      jsonEncode(
        _settings.toJson()..["mqttIntegration"] = null,
      ),
    );
  }

  void _publishAppVersion() {
    _publish("app_version", packageInfo.version);
    _publish("app_build", packageInfo.buildNumber);
  }

  void _publishControlState() {
    final actionManager = getIt<ActionManager>();
    _publishListeningState(actionManager.listeningForActions);
    if (allowControl) {
      _publishActions(actionManager.current, actionManager.currentScopes);
      _publishActionCallHistory(actionManager.actionHistory);
      publishHomeAssistantNotifyDiscoveryTopic(
        integrationName: _notifyIntegrationName,
        commandTopic: "$rootTopic/notify",
      );
    } else {
      // These are retained, so clear them to not suggest that the actions still work.
      _clearTopic("actions/list");
      _clearTopic("actions/scopes");
      _clearTopic("actions/call_history");
      if (canDoHomeAssistantDiscovery) {
        _clearFullTopic(_discoveryTopic("select", _actionsIntegrationName));
        _clearFullTopic(_discoveryTopic("notify", _notifyIntegrationName));
      }
    }
  }

  void _publishActions(List<AppAction> actions, List<String> scopes) {
    if (!allowControl) return;
    _publish(
      "actions/list",
      jsonEncode(actions.map((a) => a.toJson()).toList()),
      retain: true,
    );
    publishHomeAssistantSelectDiscoveryTopic(integrationName: _actionsIntegrationName, options: actions.map((a) => a.name).toList(), stateTopic: "None", commandTopic: "$rootTopic/actions/execute");
    _publish(
      "actions/scopes",
      jsonEncode(scopes),
      retain: true,
    );
  }

  void _publishActionCallHistory(Map<DateTime, AppActionCall> actionCalls) {
    if (!allowControl) return;
    var actionCallsMap = actionCalls.map((k, v) => MapEntry(k.toIso8601String(), v.toJson()));
    var actionCallsJson = jsonEncode(actionCallsMap);
    _publish(
      "actions/call_history",
      actionCallsJson,
      retain: true,
    );
  }

  void _publishListeningState(bool isListening) {
    _publish(_listeningTopic, isListening ? "true" : "false", retain: true);
  }

  void _publishLastResponse(AppActionResponse? response) {
    if (response == null) return;
    _publish("actions/execute/result", jsonEncode(response.toJson()), retain: false);
  }

  void _clearTopic(String topic) => _clearFullTopic('$rootTopic/$topic');

  void _clearFullTopic(String topic) {
    if (_client == null || _connectionState != ConnectionState.connected) return;

    _client!.publishMessage(
      topic,
      MqttQos.atMostOnce,
      MqttPayloadBuilder().payload!,
      retain: true,
    );
  }

  // ///////////// //
  // Subscriptions //
  // ///////////// //

  void _createSubscriptions() {
    _client!.updates!.listen((messageList) {
      MqttPublishMessage? message;
      try {
        // From example: mqtt5_server_client_secure.dart
        message = messageList[0].payload as MqttPublishMessage;

        switch (message) {
          case MqttPublishMessage(:final variableHeader, :final payload) when variableHeader!.topicName == "$rootTopic/update_settings":
            if (payload.length == 0) return;
            _clearTopic("update_settings");
            _onSettingsMessage(const Utf8Decoder().convert(payload.message!));
          case MqttPublishMessage(:final variableHeader, :final payload) when variableHeader!.topicName == "$rootTopic/actions/execute":
            if (payload.length == 0) return;
            _clearTopic("actions/execute");
            _onActionMessage(const Utf8Decoder().convert(payload.message!));
          case MqttPublishMessage(:final variableHeader, :final payload) when variableHeader!.topicName == "$rootTopic/notify":
            if (payload.length == 0) return;
            _clearTopic("notify");
            _onNotifyMessage(const Utf8Decoder().convert(payload.message!));
          default:
            logWarning("Received unknown published MQTT message: $message");
        }
      } catch (e) {
        logError("Failed to parse published MQTT message (length: ${message?.payload.length}): $e");
      }
    });

    _subscribeToTopic('update_settings');
    if (allowControl) _updateControlSubscriptions();
  }

  void _updateControlSubscriptions() {
    if (_client == null || _connectionState != ConnectionState.connected) return;
    for (final topic in const ['actions/execute', 'notify']) {
      if (allowControl) {
        _subscribeToTopic(topic);
      } else {
        _client!.unsubscribeStringTopic("$rootTopic/$topic");
      }
    }
  }

  void _subscribeToTopic(String relativeTopic) {
    _client!.subscribe(
      "${getIt<SettingsManager>().settings.mqttIntegration.rootTopic}/$relativeTopic",
      MqttQos.atMostOnce,
    );

    // TODO: error handling?
  }

  void _onSettingsMessage(String message) {
    logInfo("Received settings update from MQTT");
    Settings settings = Settings.fromJson(jsonDecode(message));
    getIt<SettingsManager>().updateAndSave(settings.copyWith(
      // Don't copy these settings from MQTT. In particular, others should not be able to turn on the control API.
      mqttIntegration: getIt<SettingsManager>().settings.mqttIntegration,
      control: getIt<SettingsManager>().settings.control,
    ));
    logInfo("Loaded settings data from MQTT");
  }

  /// Decodes [message] when it is a JSON object. Returns null for anything else, such as plain text.
  Map<String, dynamic>? _tryDecodeObject(String message) {
    try {
      final dynamic decoded = jsonDecode(message);
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  void _onActionMessage(String message) {
    logInfo("Received action command by MQTT: $message");
    final json = _tryDecodeObject(message);
    if (json == null) {
      // Home Assistant's select entity sends only the name of the action.
      unawaited(getIt<ActionManager>().callAction(message));
      return;
    }

    final AppActionCall call;
    try {
      call = AppActionCall.fromJson(json);
    } catch (e) {
      unawaited(getIt<ActionManager>().refuseAction("Invalid action call: $e"));
      return;
    }
    unawaited(getIt<ActionManager>().callAction(call.tool, parameters: call.arguments));
  }

  void _onNotifyMessage(String message) {
    logInfo("Received notify message from MQTT: $message");
    final json = _tryDecodeObject(message);
    final notification = json != null ? NotificationRequest.fromJson(json) : NotificationRequest(message: message);
    logInfo("Received notification request: $notification");
    getIt<NotificationsManager>().addNotificationRequest(notification);
  }

  // ////////////////////////// //
  // Home Assistant integration //
  // ////////////////////////// //

  bool get canDoHomeAssistantDiscovery => _client != null && getIt<SettingsManager>().settings.mqttIntegration.enableHomeAssistantDiscovery;
  String get discoveryTopicPrefix => getIt<SettingsManager>().settings.mqttIntegration.homeAssistantDiscoveryTopicPrefix;
  String get componentId => getIt<SettingsManager>().settings.mqttIntegration.homeAssistantComponentId;

  static const _actionsIntegrationName = "actions";
  static const _notifyIntegrationName = "Show notification";

  String _discoveryTopic(String component, String integrationName) =>
      '$discoveryTopicPrefix/$component/$componentId/${Casing.snakeCase(integrationName)}/config';

  HomeAssistantDevice get homeAssistantDevice => HomeAssistantDevice(
      identifiers: [getIt<SettingsManager>().settings.mqttIntegration.homeAssistantComponentId],
      manufacturer: "MomentoBooth",
      model: "Photobooth",
      name: "MomentoBooth instance on ${Platform.localHostname}",
      softwareVersion: '${packageInfo.version} build ${packageInfo.buildNumber}',
    );

  void publishHomeAssistantDiscoveryTopics() {
    if (!canDoHomeAssistantDiscovery) return;

    // Stats
    for (MapEntry<String, dynamic> statsEntry in _lastPublishedStats.entries) {
      publishHomeAssistantSensorDiscoveryTopic(
        integrationName: toBeginningOfSentenceCase(Casing.lowerCase(statsEntry.key))!,
        stateTopic: "$rootTopic/stats/${Casing.snakeCase(statsEntry.key)}",
      );
    }

    // Screen
    publishHomeAssistantSensorDiscoveryTopic(
      integrationName: "Current screen",
      stateTopic: "$rootTopic/current_screen",
    );

    // Capture state
    publishHomeAssistantSensorDiscoveryTopic(
      integrationName: "Capture state",
      stateTopic: "$rootTopic/capture_state",
    );
    publishHomeAssistantDeviceTriggerDiscoveryTopic(
      integrationName: "Capture state",
      payload: CaptureState.idle.mqttValue,
      stateTopic: "$rootTopic/capture_state",
    );
    publishHomeAssistantDeviceTriggerDiscoveryTopic(
      integrationName: "Capture state",
      payload: CaptureState.countdown.mqttValue,
      stateTopic: "$rootTopic/capture_state",
    );
    publishHomeAssistantDeviceTriggerDiscoveryTopic(
      integrationName: "Capture state",
      payload: CaptureState.capturing.mqttValue,
      stateTopic: "$rootTopic/capture_state",
    );
  }

  void publishHomeAssistantSensorDiscoveryTopic({required String integrationName, required String stateTopic}) {
    if (!canDoHomeAssistantDiscovery) return;

    _client!.publishMessage(
      '$discoveryTopicPrefix/sensor/$componentId/${Casing.snakeCase(integrationName)}/config',
      MqttQos.atLeastOnce,
      (MqttPayloadBuilder()..addUTF8String(jsonEncode(HomeAssistantDiscoveryPayload.sensor(
              name: integrationName,
              stateTopic: stateTopic,
              uniqueId: '${Casing.snakeCase(integrationName)}_$componentId',
              device: homeAssistantDevice,
            ).toJson()))).payload!,
      retain: true,
    );
  }

  void publishHomeAssistantDeviceTriggerDiscoveryTopic({required String integrationName, required String payload, required String stateTopic}) {
    if (!canDoHomeAssistantDiscovery) return;

    final String triggerType = Casing.snakeCase(integrationName);
    final String triggerSubType = Casing.snakeCase(payload);

    _client!.publishMessage(
      '$discoveryTopicPrefix/device_automation/$componentId/${triggerType}_$triggerSubType/config',
      MqttQos.atLeastOnce,
      (MqttPayloadBuilder()
            ..addUTF8String(jsonEncode(HomeAssistantDiscoveryPayload.deviceTrigger(
              payload: payload,
              topic: stateTopic,
              type: triggerType,
              subtype: triggerSubType,
              device: homeAssistantDevice,
            ).toJson())))
          .payload!,
      retain: true,
    );
  }

  void publishHomeAssistantSelectDiscoveryTopic({required String integrationName, required List<String> options, required String stateTopic, required String commandTopic}) {
    if (!canDoHomeAssistantDiscovery) return;

    _client!.publishMessage(
      _discoveryTopic("select", integrationName),
      MqttQos.atLeastOnce,
      (MqttPayloadBuilder()
            ..addUTF8String(jsonEncode(HomeAssistantDiscoveryPayload.select(
              name: integrationName,
              options: options,
              stateTopic: stateTopic,
              commandTopic: commandTopic,
              device: homeAssistantDevice,
              uniqueId: '${Casing.snakeCase(integrationName)}_$componentId',
            ).toJson())))
          .payload!,
      retain: true,
    );
  }

  void publishHomeAssistantNotifyDiscoveryTopic({required String integrationName, required String commandTopic}) {
    if (!canDoHomeAssistantDiscovery) return;

    _client!.publishMessage(
      _discoveryTopic("notify", integrationName),
      MqttQos.atLeastOnce,
      (MqttPayloadBuilder()
            ..addUTF8String(jsonEncode(HomeAssistantDiscoveryPayload.notify(
              name: integrationName,
              commandTopic: commandTopic,
              device: homeAssistantDevice,
              uniqueId: '${Casing.snakeCase(integrationName)}_$componentId',
            ).toJson())))
          .payload!,
      retain: true,
    );
  }

}
