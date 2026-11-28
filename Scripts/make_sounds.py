#!/usr/bin/env python3
"""Genera los pitidos de la sesión (WAV mono 44,1 kHz) sin dependencias."""
import math, pathlib, struct, wave

OUT = pathlib.Path(__file__).resolve().parent.parent / "App/Resources/Sounds"

def tone(path, notes, volume=0.5, rate=44100):
    frames = bytearray()
    for freq, secs in notes:
        n = int(rate * secs)
        for i in range(n):
            env = min(1, i / 400, (n - i) / 2000)  # ataque y caída suaves, sin clics
            frames += struct.pack("<h", int(32767 * volume * env * math.sin(2 * math.pi * freq * i / rate)))
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate); w.writeframes(bytes(frames))

OUT.mkdir(parents=True, exist_ok=True)
tone(OUT / "tick.wav", [(880, 0.12)])                 # cuenta atrás 3-2-1
tone(OUT / "go.wav", [(660, 0.10), (990, 0.22)])      # empieza un tramo
print("Sonidos en", OUT)
