#!/usr/bin/env python3
"""Synthesises the miss, low-health, clear and menu sounds, so the game needs no sound files from elsewhere.

All of them share one palette so they read as one family with the combo sounds (tools/make_combo_sounds.py):
the same bell (a sine plus a faster-decaying partial at 2.76x), the same root C6 and the same soft noise.
Confirm and "on" go up, back and "off" go down (Brewster's earcons). Every file is dry: clear (and fail,
from tools/make_fail_sound.py) get the environment's room at play time from the Stinger bus
(game/event_driver.gd STINGER_ROOMS).

miss: a dull swipe that drops away, low where a cut is bright, with no click at its start: the blade met nothing (owner,
2026-12-23: tell perfect from miss by ear; down is "off" in this family). It was an airy swipe up where the cuts are.
low_health: one heartbeat (lub-dub) that loops, played while the health bar is in danger.
clear: a rising major chord, slower and lower than the combo milestone so the two don't blur.
ui_hover: a very soft high tick, at most 30 ms, for the laser landing on a button.
ui_back: two low bell notes falling, for back and close buttons.
toggle_on / toggle_off: two quick high notes rising / falling, for switches and modifier chips.
warning: the same high note twice, quick, for the red warning icon appearing by the song menu (a repeat asks for
attention without the alarm of a rising pitch, Edworthy et al. 1991).
pause: three bell notes falling C6 G5 C5, the song stopping; resuming already has the countdown ticks.

Rerun after changing a value here (standard library only):
    python3 tools/make_feedback_sounds.py
"""
import math
import random
import struct
import wave
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "game" / "data"
RATE = 44100
C6 = 1046.5
# semitone ratios from C
E, G = 2 ** (4 / 12), 2 ** (7 / 12)


def bell(freq: float, seconds: float, decay: float) -> list[float]:
    out = []
    for i in range(int(seconds * RATE)):
        t = i / RATE
        attack = min(t / 0.003, 1.0)
        tone = math.sin(2 * math.pi * freq * t) * math.exp(-t / decay)
        tone += 0.35 * math.sin(2 * math.pi * freq * 2.76 * t) * math.exp(-t / (decay * 0.3))
        out.append(attack * tone)
    return out


def noise(seconds: float, smooth: float, seed: int) -> list[float]:
    """One-pole low-passed white noise; smooth near 1 is darker."""
    rng = random.Random(seed)
    out, y = [], 0.0
    for _ in range(int(seconds * RATE)):
        y = smooth * y + (1 - smooth) * rng.uniform(-1, 1)
        out.append(y)
    return out


def bandpass(samples: list[float], centre: list[float], q: float) -> list[float]:
    """Resonant band-pass (RBJ cookbook biquad) with a centre frequency per sample, for sweeps."""
    out = []
    x1 = x2 = y1 = y2 = 0.0
    for x, f in zip(samples, centre):
        w = 2.0 * math.pi * f / RATE
        alpha = math.sin(w) / (2.0 * q)
        a0 = 1.0 + alpha
        b0, b2 = alpha / a0, -alpha / a0
        a1, a2 = -2.0 * math.cos(w) / a0, (1.0 - alpha) / a0
        y = b0 * x + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1, y2, y1 = x1, x, y1, y
        out.append(y)
    return out


def glide(f_from: float, f_to: float, seconds: float, decay: float) -> list[float]:
    """A sine gliding exponentially from f_from to f_to."""
    out, phase = [], 0.0
    for i in range(int(seconds * RATE)):
        t = i / RATE
        phase += 2 * math.pi * f_from * (f_to / f_from) ** (t / seconds) / RATE
        out.append(min(t / 0.005, 1.0) * math.sin(phase) * math.exp(-t / decay))
    return out


def mix_at(dest: list[float], src: list[float], start: float, gain: float) -> None:
    offset = int(start * RATE)
    dest.extend([0.0] * max(0, offset + len(src) - len(dest)))
    for i, v in enumerate(src):
        dest[offset + i] += v * gain


def save(name: str, samples: list[float], peak_db: float) -> None:
    peak = max(abs(s) for s in samples)
    gain = 10 ** (peak_db / 20) / peak
    # 5 ms fade at the end so it never clicks (and a loop meets silence at both ends)
    fade = int(0.005 * RATE)
    for i in range(fade):
        samples[-1 - i] *= i / fade
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s * gain)) * 32767)) for s in samples))
    print(OUT / name, f"{len(samples) / RATE:.2f} s")


# miss: noise swept down 1.3 kHz -> 220 Hz through a band-pass, swelling in and out, over a soft falling tone
seconds = 0.28
n = int(seconds * RATE)
sweep = [1300.0 * (220.0 / 1300.0) ** (i / n) for i in range(n)]
air = bandpass(noise(seconds, 0.3, 7), sweep, 1.2)
top = max(abs(v) for v in air)
drop = glide(330.0, 110.0, seconds, 0.12)
miss = [(v / top + 0.45 * drop[i]) * math.sin(math.pi * (i / n) ** 0.7) for i, v in enumerate(air)]
save("miss.wav", miss, -12.0)

# low_health: lub-dub at 75 beats a minute (0.8 s loop), each beat a low falling thump
heart: list[float] = [0.0] * int(0.8 * RATE)
mix_at(heart, glide(90.0, 45.0, 0.16, 0.05), 0.0, 1.0)
mix_at(heart, glide(80.0, 40.0, 0.14, 0.04), 0.2, 0.7)
del heart[int(0.8 * RATE):]
save("low_health.wav", heart, -10.0)

# clear: C5 G5 C6 E6 G6 rising, slower than the milestone, all ringing together at the end
clear: list[float] = []
for k, ratio in enumerate([0.5, G / 2, 1.0, E, G]):
    mix_at(clear, bell(C6 * ratio, 1.4, 0.45), k * 0.09, 0.7 if k < 4 else 1.0)
save("clear.wav", clear, -6.0)

save("ui_hover.wav", bell(C6 * 2.0, 0.03, 0.008), -20.0)

back: list[float] = []
mix_at(back, bell(C6 * G / 2, 0.15, 0.05), 0.0, 1.0)
mix_at(back, bell(C6 / 2, 0.2, 0.07), 0.06, 1.0)
save("ui_back.wav", back, -10.0)

on: list[float] = []
mix_at(on, bell(C6 * E, 0.08, 0.025), 0.0, 0.8)
mix_at(on, bell(C6 * 2.0, 0.1, 0.03), 0.035, 1.0)
save("toggle_on.wav", on, -12.0)

off: list[float] = []
mix_at(off, bell(C6 * 2.0, 0.08, 0.025), 0.0, 0.8)
mix_at(off, bell(C6 * E, 0.1, 0.03), 0.035, 1.0)
save("toggle_off.wav", off, -14.0)

warning: list[float] = []
mix_at(warning, bell(C6 * G, 0.12, 0.04), 0.0, 1.0)
mix_at(warning, bell(C6 * G, 0.2, 0.06), 0.12, 1.0)
save("warning.wav", warning, -10.0)

pause: list[float] = []
for k, ratio in enumerate([1.0, G / 2, 0.5]):
    mix_at(pause, bell(C6 * ratio, 0.3, 0.09), k * 0.07, 1.0)
save("pause.wav", pause, -10.0)
