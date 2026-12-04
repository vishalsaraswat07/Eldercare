# BLE protocol

Version 1.1. The ESP32 is a BLE peripheral; the app is the central. All
application data is UTF-8 JSON, one object per line (NDJSON), sent as BLE
notifications from the device and writes to the device.

The link is **not authenticated or encrypted**. Do not send secrets over it.

## GATT

| Item | UUID |
| --- | --- |
| Service | `6e400001-b5a3-f393-e0a9-e50e24dcca9e` |
| RX (phone -> device), write / write-no-response | `6e400002-b5a3-f393-e0a9-e50e24dcca9e` |
| TX (device -> phone), notify | `6e400003-b5a3-f393-e0a9-e50e24dcca9e` |

Device name advertised: `ELDERCARE_ONE`.

## Framing

- A message is a JSON object followed by `\n`.
- The firmware has no MTU negotiation, so it splits each line into 20-byte
  notifications. The app concatenates notifications until `\n` before parsing.
  Never assume one notification equals one message.
- Unknown JSON fields are ignored by both sides.

## Message envelope

Every device message has:

| Field | Type | Meaning |
| --- | --- | --- |
| `protocol_version` | string | `"1.1"` |
| `type` | string | `sensor`, `status`, `alert`, `ack`, `error` |
| `device` | string | `"ELDERCARE_ONE"` |

## `sensor` (device -> phone, every 500 ms)

| Field | Type | Notes |
| --- | --- | --- |
| `timestamp` | integer | Device uptime in seconds; **not** wall-clock. Phone ignores it. |
| `heart_rate` | integer | bpm, `0` when invalid |
| `spo2` | number | percent, `0` when invalid |
| `heart_rate_valid` | bool | |
| `spo2_valid` | bool | |
| `accel_x/y/z` | number | g |
| `gyro_x/y/z` | number | degrees per second |
| `accel_magnitude` | number | g, total magnitude |
| `motion` | string | `STILL`, `MOVING`, `ACTIVE`, `UNAVAILABLE` |
| `fall_detected` | bool | true on the packet after an impact trigger |
| `max30102`, `mpu6050` | bool | sensor health |
| `valid` | bool | motion data usable |

```json
{"protocol_version":"1.1","type":"sensor","device":"ELDERCARE_ONE","timestamp":42,"heart_rate":72,"spo2":97.0,"heart_rate_valid":true,"spo2_valid":true,"accel_x":0.01,"accel_y":-0.02,"accel_z":1.00,"gyro_x":0.4,"gyro_y":-0.2,"gyro_z":0.1,"accel_magnitude":1.00,"motion":"STILL","fall_detected":false,"max30102":true,"mpu6050":true,"valid":true}
```

The app only stores readings with a plausible value (heart rate > 0, SpO2
between 1 and 100). It sets `receivedAt` to phone time and marks data stale
after 12 seconds without a new reading.

## `status` (device -> phone, every 5 s and after commands)

| Field | Type | Notes |
| --- | --- | --- |
| `connection` | string | `connected` / `disconnected` |
| `firmware_version` | string | e.g. `1.0.0` |
| `max30102`, `mpu6050` | bool | sensor health |
| `ble_connected` | bool | |
| `uptime_ms` | integer | |
| `alert_active` | bool | alarm currently sounding on the device |
| `alert_count` | integer | since boot |
| `fall_threshold_g`, `fall_jerk_g` | number | active thresholds |
| `button` | bool | true while pressed |

## `alert` (device -> phone, on event)

| Field | Type | Notes |
| --- | --- | --- |
| `event` | string | `SOS` or `POSSIBLE_FALL` |
| `source` | string | `button`, `mpu6050` |
| `message` | string | human-readable |
| `timestamp` | integer | device uptime seconds |

```json
{"protocol_version":"1.1","type":"alert","device":"ELDERCARE_ONE","event":"SOS","source":"button","message":"SOS button pressed","timestamp":120}
```

The app deduplicates the same alert `type` within a 5-second cooldown and runs
the emergency flow for SOS only. A possible fall creates an event and an
informational notification; it does not open the emergency screen.

## Commands (phone -> device)

Write a plain ASCII command to RX, optionally followed by a JSON payload.

| Command | Action | Reply |
| --- | --- | --- |
| `GET_STATUS` | Sends a fresh status | `ack` |
| `GET_SENSOR_DATA` | Sends one sensor message | `ack` |
| `TEST_LED_RED` | Red LED on for ~1.5 s | `ack` |
| `TEST_LED_GREEN` | Green LED on for ~1.5 s | `ack` |
| `TEST_VIBRATION` | Motor on for ~0.6 s | `ack` |
| `STOP_ALERT` | Stops LED/motor and clears alert state | `ack` |
| `ACK_ALERT` | Same as `STOP_ALERT` | `ack` |
| `SET_MOTION_CONFIG {json}` | Updates fall thresholds, persists in NVS | `ack` |

`SET_MOTION_CONFIG` payload:

```json
{"fall_threshold_g":2.1,"fall_jerk_g":2.0}
```

Clamps: threshold 1.5-4.0 g, jerk 0.5-6.0 g per 50 ms sample. The app maps
Settings -> Fall sensitivity to these values.

## `ack` and `error`

```json
{"protocol_version":"1.1","type":"ack","device":"ELDERCARE_ONE","command":"TEST_LED_RED","ok":true}
{"protocol_version":"1.1","type":"error","device":"ELDERCARE_ONE","command":"FOO","message":"Unsupported command"}
```

## Power-on and reconnect behaviour

- The device advertises as `ELDERCARE_ONE`; only one phone connection is
  supported at a time.
- On disconnect the device restarts advertising automatically.
- The app reconnects to the last device when enabled, using backoff up to about
  30 s, until the user disconnects or the app stops.
- The device has no real-time clock. All wall-clock display and storage uses
  the phone's time.
- No pairing or bonding is used.

## Intentionally not supported

- Multiple simultaneous central connections
- Firmware updates over BLE (flash over USB)
- Cloud upload, remote commands or accounts
- Encrypted or authenticated transport
- Confirmed SMS delivery (the app only opens the composer)
