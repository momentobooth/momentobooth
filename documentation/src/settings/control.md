External applications, such as Home Assistant, can press the buttons of the app and show notifications through the [Control API](./control_API.md). This works through MQTT, which is set up in the [MQTT settings](./settings_mqtt.md).

### Enable control features
Publishes the available actions and listens for commands. Anyone with access to the MQTT broker can then control the booth, so keep this disabled when it is not used. The control settings can only be changed in the app, not through MQTT.

### Control disable duration after touch
Ignores commands during this time after someone touched the screen, so an external application does not interfere with someone who is using the booth.  
**Unit:** Milliseconds

### Control history retention duration
How long executed actions are kept in the published history, which external applications can use as context. Older actions are removed when the next one is executed.  
**Unit:** Seconds
