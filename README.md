# XIAO ESP32-S3 WiFi Intercom

This project implements a real-time audio intercom system. It captures high-quality voice from a **XIAO ESP32-S3** and streams it over WiFi (UDP) to a Python receiver on a computer.

## What it does
- **Audio Capture:** Uses the onboard PDM microphone to capture 48kHz, 16-bit mono audio.
- **Dual-Core Processing:**
  - **Core 0:** Handles the timing-sensitive I2S audio capture.
  - **Core 1:** Manages the WiFi stack and UDP transmission.
- **Low Latency:** Uses raw UDP packets to ensure the voice arrives with minimal lag.
- **Python Receiver:** A simple script (`main.py`) receives the data and plays it back through your computer's speakers.

## How I work with it
The development is orchestrated via a `Makefile` with a remote-build pattern:
- `make push`: Syncs code to the build server.
- `make build`: Compiles the binary remotely.
- `make flash`: Locally flashes the firmware over USB-C.
- `python main.py`: Starts the receiver on your computer.

## The Hardware
- **Board:** Seeed Studio XIAO ESP32-S3.
- **Microphone:** Onboard PDM mic (I2S).
- **Sampling:** 48,000 Hz, 16-bit.

## Structure
- `src/main.cpp`: The I2S capture and UDP sender logic.
- `main.py`: The Python script for audio playback.
- `platformio.ini`: Audio library and XIAO build flags.