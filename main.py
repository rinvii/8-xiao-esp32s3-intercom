import socket
import sounddevice as sd
import numpy as np
import queue
import sys

# Config
UDP_PORT = 4444
SAMPLE_RATE = 48000
CHANNELS = 1
BLOCK_SIZE = 256

audio_queue = queue.Queue()

def audio_callback(outdata, frames, time, status):
    if status:
        print(status, file=sys.stderr)
    try:
        data = audio_queue.get_nowait()
        if len(data) < len(outdata):
            outdata[: len(data)] = data
            outdata[len(data) :] = 0
        else:
            outdata[:] = data[: len(outdata)]
    except queue.Empty:
        outdata.fill(0)

def main():
    print(f"Server on port {UDP_PORT}...")
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.bind(("0.0.0.0", UDP_PORT))
    sock.settimeout(1.0)

    stream = sd.OutputStream(
        samplerate=SAMPLE_RATE,
        channels=CHANNELS,
        dtype="int16",
        blocksize=BLOCK_SIZE,
        callback=audio_callback,
    )

    with stream:
        try:
            while True:
                try:
                    packet, addr = sock.recvfrom(4096)
                    audio_data = np.frombuffer(packet, dtype=np.int16).reshape(-1, CHANNELS)
                    audio_queue.put(audio_data)
                except socket.timeout:
                    continue
        except KeyboardInterrupt:
            print("\nExit")

if __name__ == "__main__":
    main()