# Wiring and bill of materials

> ElderCare One is not a medical device. Build it as a prototype and never use
> it as the only way to call for help.

## Bill of materials

| Part | Quantity | Notes |
| --- | --- | --- |
| ESP32 DevKit v1 (ESP32-WROOM-32) | 1 | 3.3 V logic, BLE built in |
| MAX30102 breakout | 1 | Heart rate / SpO2, I2C address 0x57 |
| MPU6050 breakout | 1 | Accelerometer + gyroscope, I2C address 0x68 |
| Momentary push button | 1 | Large, easy to press |
| 5 mm red LED | 1 | Alert indicator |
| 5 mm green LED | 1 | Connection indicator |
| Resistors 220 ohm | 2 | LED current limiting |
| Vibration motor (3 V coin type) | 1 | With driver, see below |
| Logic-level N-channel MOSFET (e.g. IRLZ44N, AO3400) | 1 | Motor switch |
| 1N4007 or 1N5819 diode | 1 | Flyback protection |
| 1 k resistor | 1 | MOSFET gate |
| 100 nF and 10 uF capacitors | 2 | Decoupling near sensors |
| Breadboard, jumpers, USB cable | | 5 V from USB powers the boards |

Do **not** drive the motor directly from a GPIO and do not use a bare 2N7000
for a coin motor at 3.3 V gate drive: use a logic-level MOSFET with the diode
across the motor.

## Pin map (firmware defaults)

| Function | ESP32 pin | Notes |
| --- | --- | --- |
| I2C SDA | GPIO 21 | Both sensors share the bus |
| I2C SCL | GPIO 22 | 100-400 kHz |
| SOS button | GPIO 18 | Other leg to GND; `INPUT_PULLUP`, pressed = LOW |
| Red LED | GPIO 19 | GPIO -> 220 ohm -> LED -> GND |
| Green LED | GPIO 23 | GPIO -> 220 ohm -> LED -> GND |
| Motor gate | GPIO 25 | GPIO -> 1 k -> MOSFET gate; 10 k gate to GND |
| 3V3 | 3V3 | MAX30102 VIN, MPU6050 VCC |
| GND | GND | Common ground for all parts |

## I2C bus

Both sensors are 3.3 V devices. Connect SDA to GPIO 21 and SCL to GPIO 22 on
both, plus 3V3 and GND. Many breakouts already include pull-ups; if not, add
4.7 k pull-ups from SDA and SCL to 3V3. Keep wires short.

Typical addresses: MAX30102 `0x57`, MPU6050 `0x68` (AD0 low). The firmware
probes MPU6050 at `0x68`.

## Motor driver

```
GPIO 25 --[1k]-- Gate
                 |
              10k to GND
Source -> GND
Drain  -> Motor (-)
Motor (+) -> 3V3 (or separate 3 V supply)
Diode across motor: cathode to (+), anode to Drain
```

Use a separate supply if the motor draws more than the board can provide, and
join the grounds. The firmware keeps the motor on during an active alert and
pulses it for the vibration test.

## Button and LEDs

- Button: GPIO 18 to GND. Internal pull-up is enabled; no external resistor
  required. Mount it where the wearer can reach it easily.
- Red LED: alert/fall indication (blinks during an alert).
- Green LED: on while a phone is connected; also blinks for the green test.

## Assembly steps

1. Power off and unplug everything.
2. Wire I2C: 3V3, GND, SDA 21, SCL 22 to both sensors.
3. Wire the button between GPIO 18 and GND.
4. Wire LEDs with 220 ohm resistors to GPIO 19 and GPIO 23.
5. Build the MOSFET motor circuit with the flyback diode; double-check polarity.
6. Add 100 nF and 10 uF decoupling capacitors near the sensor power pins.
7. Power from USB, open the Arduino serial monitor at 115200 and confirm the
   boot lines report both sensors ready.
8. Flash the firmware (see `FIRMWARE_FLASHING.md`), then test from the app.

## Safety and enclosure

- Use a ventilated enclosure; do not press the MAX30102 hard against skin.
- Keep the electronics away from moisture; a finger-only sensor window helps.
- Secure the battery and wiring so the device cannot be pulled or swallowed.
- The device is a prototype: inspect wiring before each long use.
- A fall can damage the device; treat a missing connection as a reason to check
  on the wearer, not as proof that they are fine.
