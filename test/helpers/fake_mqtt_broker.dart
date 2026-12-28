import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// A minimal MQTT 5 broker for a single client, which records what the client publishes and subscribes to.
class FakeMqttBroker {

  final ServerSocket _server;
  Socket? _client;
  List<int> _buffer = [];

  /// Every message the client published, in order.
  final List<({String topic, String payload})> published = [];
  final Set<String> subscriptions = {};

  /// The last will of the client, which is added to [published] when the client is gone.
  ({String topic, String payload})? _will;

  FakeMqttBroker._(this._server) {
    _server.listen((socket) {
      _client = socket;
      _buffer = [];
      socket.listen(_onData, onError: (_) {}, onDone: _publishWill);
    });
  }

  static Future<FakeMqttBroker> start() async => FakeMqttBroker._(await ServerSocket.bind(InternetAddress.loopbackIPv4, 0));

  int get port => _server.port;

  List<String> payloadsOf(String topic) => [for (final message in published) if (message.topic == topic) message.payload];

  void send(String topic, String payload) => _send(0x30, [..._string(topic), 0, ...utf8.encode(payload)]);

  void dropConnection() => _client!.destroy();

  Future<void> stop() async {
    _client?.destroy();
    await _server.close();
  }

  void _onData(Uint8List data) {
    _buffer.addAll(data);
    while (true) {
      final length = _variableLength(_buffer, 1);
      if (length == null || _buffer.length < length.end + length.value) return;
      final header = _buffer.first;
      final body = _buffer.sublist(length.end, length.end + length.value);
      _buffer = _buffer.sublist(length.end + length.value);
      _onPacket(header, body);
    }
  }

  void _publishWill() {
    if (_will case final will?) published.add(will);
    _will = null;
  }

  void _onPacket(int header, List<int> body) {
    switch (header >> 4) {
      case 1: // CONNECT
        _will = _readWill(body);
        _send(0x20, [0, 0, 0]);
      case 3: // PUBLISH
        final topic = _readString(body, 0);
        int position = topic.end;
        if ((header >> 1) & 3 > 0) {
          _send(0x40, [body[position], body[position + 1], 0, 0]);
          position += 2;
        }
        final properties = _variableLength(body, position)!;
        published.add((topic: topic.value, payload: utf8.decode(body.sublist(properties.end + properties.value))));
      case 8: // SUBSCRIBE
        final topics = _readTopics(body, bytesAfterTopic: 1);
        subscriptions.addAll(topics);
        _send(0x90, [body[0], body[1], 0, for (final _ in topics) 0]);
      case 10: // UNSUBSCRIBE
        final topics = _readTopics(body, bytesAfterTopic: 0);
        subscriptions.removeAll(topics);
        _send(0xB0, [body[0], body[1], 0, for (final _ in topics) 0]);
      case 12: // PINGREQ
        _send(0xD0, []);
      case 14: // DISCONNECT, a normal one (without a reason or with reason 0) discards the will.
        if (body.isEmpty || body.first == 0) _will = null;
        // The client leaves it to the broker to close the connection.
        _publishWill();
        _client!.destroy();
    }
  }

  ({String topic, String payload})? _readWill(List<int> body) {
    int position = _readString(body, 0).end + 1; // Protocol name and version
    final hasWill = body[position] & 4 > 0;
    position += 3; // Flags and keep alive
    final properties = _variableLength(body, position)!;
    position = _readString(body, properties.end + properties.value).end; // Client identifier
    if (!hasWill) return null;
    final willProperties = _variableLength(body, position)!;
    final topic = _readString(body, willProperties.end + willProperties.value);
    return (topic: topic.value, payload: _readString(body, topic.end).value);
  }

  List<String> _readTopics(List<int> body, {required int bytesAfterTopic}) {
    final properties = _variableLength(body, 2)!;
    int position = properties.end + properties.value;
    final topics = <String>[];
    while (position < body.length) {
      final topic = _readString(body, position);
      topics.add(topic.value);
      position = topic.end + bytesAfterTopic;
    }
    return topics;
  }

  void _send(int header, List<int> body) {
    final length = <int>[];
    int remaining = body.length;
    do {
      length.add(remaining % 128 | (remaining >= 128 ? 128 : 0));
      remaining ~/= 128;
    } while (remaining > 0);
    _client!.add([header, ...length, ...body]);
  }

  static List<int> _string(String value) {
    final bytes = utf8.encode(value);
    return [bytes.length >> 8, bytes.length & 0xFF, ...bytes];
  }

  static ({String value, int end}) _readString(List<int> data, int start) {
    final end = start + 2 + (data[start] << 8 | data[start + 1]);
    return (value: utf8.decode(data.sublist(start + 2, end)), end: end);
  }

  static ({int value, int end})? _variableLength(List<int> data, int start) {
    int value = 0;
    for (int i = 0; start + i < data.length; i++) {
      final byte = data[start + i];
      value |= (byte & 127) << (7 * i);
      if (byte < 128) return (value: value, end: start + i + 1);
    }
    return null;
  }

}
