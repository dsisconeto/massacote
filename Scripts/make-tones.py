"""Render the original Pulso sound set as stereo PCM."""

import math
import struct
import sys
import wave
from pathlib import Path

RATE = 44_100
TAU = math.tau

# Start, duration, frequency, end/start pitch ratio, gain, timbre, panorama.
SCORES = {
    "orbit": [
        (0.00, .27, 392.00, 1.03, .56, "glass", -.35),
        (.13, .30, 523.25, 1.02, .64, "glass", .02),
        (.29, .53, 659.25, 1.00, .79, "glass", .27),
        (.33, .48, 261.63, 1.00, .25, "soft", -.18),
    ],
    "fracture": [
        (.00, .24, 328.00, .76, .72, "grain", -.27),
        (.20, .32, 233.08, .67, .76, "grain", .22),
        (.22, .36, 146.83, .83, .40, "soft", .00),
    ],
    "beacon": [
        (.00, .23, 293.66, .98, .63, "hollow", -.28),
        (.08, .20, 440.00, 1.00, .43, "hollow", -.08),
        (.39, .24, 293.66, .98, .63, "hollow", .25),
        (.47, .26, 523.25, 1.01, .45, "hollow", .07),
    ],
    "signal": [
        (.00, .19, 466.16, .99, .73, "reed", -.16),
        (.23, .23, 415.30, 1.05, .66, "reed", .16),
        (.24, .24, 311.13, 1.01, .21, "soft", .12),
    ],
    "pulse": [
        (.00, .15, 440.00, 1.19, .73, "pulse", -.20),
        (.21, .15, 440.00, 1.19, .73, "pulse", .20),
        (.42, .24, 523.25, 1.19, .82, "pulse", .00),
        (.44, .22, 220.00, .89, .22, "grain", -.04),
    ],
    "ripple": [
        (.00, .34, 493.88, .87, .68, "glass", -.32),
        (.23, .37, 349.23, .94, .60, "hollow", .24),
    ],
    "drift": [
        (.00, .41, 329.63, 1.00, .62, "soft", -.23),
        (.12, .42, 440.00, 1.00, .48, "soft", .24),
        (.29, .36, 554.37, .99, .30, "glass", .00),
    ],
}


def oscillator(timbre, phase, progress):
    sine = math.sin
    match timbre:
        case "glass":
            return sine(phase) + .27 * math.exp(-5 * progress) * sine(2.76 * phase)
        case "grain":
            return .79 * sine(phase + .8 * sine(1.51 * phase)) + .21 * sine(.50 * phase)
        case "hollow":
            return .85 * sine(phase) + .20 * sine(3 * phase)
        case "reed":
            return .70 * sine(phase) + .25 * sine(2 * phase) + .14 * sine(3 * phase)
        case "pulse":
            return .82 * sine(phase + .62 * sine(2 * phase)) + .19 * sine(2.04 * phase)
        case _:
            return sine(phase) + .13 * sine(2 * phase)


def render(path, score):
    frames = math.ceil((max(start + length for start, length, *_ in score) + .17) * RATE)
    stereo = [[0.0] * frames for _ in range(2)]
    for start, duration, hz, glide, gain, timbre, pan in score:
        length = round(duration * RATE)
        offset = round(start * RATE)
        for index in range(length):
            seconds = index / RATE
            progress = index / length
            attack = .035 if timbre == "soft" else .012
            envelope = min(1, seconds / attack) ** 2 * (1 - progress) ** 1.7
            phase = TAU * hz * seconds * (1 + (glide - 1) * progress / 2)
            value = gain * envelope * oscillator(timbre, phase, progress)
            for side in range(2):
                panning = math.sqrt((1 + pan * (2 * side - 1)) / 2)
                stereo[side][offset + index] += value * panning
                echo = round((.055 + .018 * side) * RATE)
                stereo[1 - side][offset + index + echo] += value * panning * .13

    peak = max(abs(value) for channel in stereo for value in channel)
    amplitude = 32767 * (.72 if path.stem == "pulse" else .62) / peak
    pcm = bytearray()
    for left, right in zip(*stereo):
        pcm.extend(struct.pack("<hh", round(left * amplitude), round(right * amplitude)))
    with wave.open(str(path), "wb") as audio:
        audio.setparams((2, 2, RATE, 0, "NONE", "not compressed"))
        audio.writeframes(pcm)


destination = Path(sys.argv[1])
destination.mkdir(parents=True, exist_ok=True)
for name, notes in SCORES.items():
    render(destination / (name + ".wav"), notes)
