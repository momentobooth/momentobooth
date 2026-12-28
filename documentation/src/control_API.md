# Control API

MomentoBooth provides a powerful **Control API** designed for hands-free operation and external automation. By exposing "actions" corresponding to UI elements (buttons, sliders, etc.) within the current "scope" shown in the app, the app can be controlled via external protocols.

A "scope" represents a navigation view shown on screen. This can be a page or a pop-up dialog.

The current implementation utilizes **MQTT** as the transport layer, allowing for deep integration with [smart home systems like Home Assistant](./home_assistant.md) or custom control modules, [such as voice control](#experimental-voice-control).

## MQTT Interface

All communication occurs relative to a `$base_topic` configured in the app settings.

The app only listens to `actions/execute` and `notify` while the control API is enabled. When it is disabled, the retained `actions/list`, `actions/scopes` and `actions/call_history` topics and the Home Assistant entities below are cleared.

### Topics and Endpoints

| Topic | Data Type | Description |
| --- | --- | --- |
| `actions/list` | `JSON Array` | Current available actions for the visible page/dialog. |
| `actions/execute` | `JSON Object` or `String` | Publish here to trigger an action, either as an object with `tool` and optionally `arguments`, or as only the name of the action. |
| `actions/execute/result` | `JSON Object` | Response to the last message on `actions/execute`. Every message gets one, also when the action is refused, unknown or fails. Messages that arrive shortly after each other are handled in order, each one when the screen shows the result of the previous one. |
| `actions/scopes` | `JSON Array` | The current navigation stack (e.g., `["Gallery", "Print Dialog"]`). |
| `actions/listening` | `Boolean` | `true` if the app is currently accepting external commands. The MQTT broker sets it to `false` when the app closes or loses its connection. |
| `actions/call_history` | `JSON Map` | Recently executed actions of the screens, both by users and by external applications. Actions older than the retention duration are removed when the next one is executed, so check the timestamps when the age matters. Actions within a dialog, such as `set_copies`, are not included. |
| `notify` | `String` or `JSON Object` | Publish text here to display a toast notification on screen, see [Notifications](#notifications). |

### Home Assistant Integration

Home Assistant entities will be published to use the control API if the [Home Assistant integration](./home_assistant.md) is enabled. The following entities are registered:

* **[MQTT Select Entity](https://www.home-assistant.io/integrations/select.mqtt/)**: Actions appear as a selectable list that updates live based on the app state.
  > [!NOTE]
  > Using the `select` action will only be successfull for actions that do not require arguments.
* **[MQTT Notify Entity](https://www.home-assistant.io/integrations/notify.mqtt/)**: Allows automations to send toast messages directly to the booth display.

## Logic and Interaction

Actions follow the buttons on screen: an action is not available when its button is hidden by the project settings, or while a photo is being printed. An executed action counts as activity, so it also postpones the return to the start screen.

The idea is that an external application can trigger the actions that are available to the user at a specific moment. To provide some feedback to the user as to what is happening and why, toast notifications can be shown with a text provided by the external application.

### The "Listening" State

To prevent interference between physical users and remote controls, the `listening` flag automatically toggles to `false` when:

* The current scope has no defined actions (e.g., Settings or Capture screens).
* **Local Interaction**: A user touches or clicks the screen. Remote control is disabled for a configurable duration after the last touch.

### Dialogs

A dialog is a scope of its own. While it is open, only its own actions are available, and they end as soon as it closes. The following dialogs have no actions, because they are meant for the operator. They have to be closed on the screen:

* The dialog to open a project, when no project is open.
* The PIN code dialog of the settings.
* The warnings that no capture mode is enabled, or that recording a video needs a gPhoto2 camera.

### Notifications

Toast notifications via the `notify` topic are displayed independently of the `listening` state, so a notification also comes through when a user has just touched the screen.

Plain text is shown for a second. Publish an object to set the display time in milliseconds:

```json
{
  "message": "Heard: take a photo",
  "duration": 3000
}
```

Notifications are hidden on the capture and video recording screens, to not distract users while their picture is taken. The display time of a notification continues meanwhile: it appears after the capture if there is time left, and is not shown at all otherwise. To make sure that a notification is seen, wait until the `capture_state` topic is `idle`.

## Data Models

The data models used by the Control API can be found in the [models folder](https://github.com/momentobooth/momentobooth/tree/main/lib/models), but can also easily be understood by inspecting the MQTT output. The core model is `AppAction`, which extends the [Model Context Protocol (MCP)](https://modelcontextprotocol.io/specification/2025-11-25/server/tools#tool) tool definition.

### JSON Examples

**An action definition (item in `actions/list`)**

```json
{
    "name": "set_copies",
    "title": "Set Copies",
    "description": "Sets the number of copies to print.",
    "examples": [
        {
            "phrase": "set copies to {copies:1}",
            "arguments": {
                "copies": 1
            }
        },
        {
            "phrase": "make {copies:three} copies",
            "arguments": {
                "copies": 3
            }
        },
        {
            "phrase": "change copies to {copies:four}",
            "arguments": {
                "copies": 4
            }
        },
        {
            "phrase": "set number of copies to {copies:2}",
            "arguments": {
                "copies": 2
            }
        }
    ],
    "inputSchema": {
        "type": "object",
        "properties": {
            "copies": {
                "type": "integer",
                "description": "The number of copies to print",
                "minimum": 1,
                "maximum": 5
            }
        },
        "required": [
            "copies"
        ],
        "additionalProperties": false
    },
    "inputSchemaExample": "{ \"copies\": integer between 1 and 5 }"
}
```

**Executing an action (`actions/execute`):**

```json
{
  "tool": "set_copies",
  "arguments": {
    "copies": 3
  }
}

```

**Execution Result (`actions/execute/result`):**

```json
{
  "success": true,
  "message": "Number of copies set to 3"
}

```

### Number of copies

`set_copies` counts the copies that users get, the same number as shown in the print dialog. Some print sizes produce several copies per print, for example when photos are printed two to a sheet. The number is then rounded up to whole prints, and limited to the `maximum` in the schema. Both change with the print size, so read `actions/list` again after `set_size`. The execution result tells which number was set, for example `Number of copies set to 4, rounded up because copies are printed 2 at a time`.

## Configuration

The following settings are available in the _Control_ section of the [general settings](./settings_general.md):

1. **Enable Control API**: Toggle the MQTT control functionality. This also requires the [MQTT integration](./settings_mqtt.md) to be set up.
2. **Control Disable Duration**: How long (in milliseconds) to ignore remote commands after a screen touch.
3. **History Retention**: How long (in seconds) to keep executed actions in the `call_history` topic.

## Experimental: Voice Control

For an implementation example using the Control API for voice-activated photo booths, visit the [MomentoVoiceControl](https://github.com/momentobooth/MomentoVoiceControl) repository.