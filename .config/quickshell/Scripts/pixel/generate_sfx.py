#!/usr/bin/env python3
"""Generate soft-volume 16-bit mono 44.1 kHz cartridge micro-SFX WAV files.

Idempotent: preserves existing `shiero_chirp.wav` and `arena_chime.wav`.
Stdlib-only (wave, math, struct).
"""
from __future__ import annotations

import math
import os
import struct
import wave
from pathlib import Path

SAMPLE_RATE = 44100


def _osc(kind: str, phase: float) -> float:
    p = phase % 1.0
    if kind == "sine":
        return math.sin(2.0 * math.pi * p)
    if kind == "triangle":
        return 4.0 * p - 1.0 if p < 0.5 else 3.0 - 4.0 * p
    if kind == "square_soft":
        # Band-softened square (fundamental + light 3rd harmonic)
        return 0.78 * math.sin(2.0 * math.pi * p) + 0.22 * math.sin(6.0 * math.pi * p)
    if kind == "noise":
        # Deterministic pseudo-noise via fast hash
        x = math.sin(phase * 12989.8) * 43758.5453
        return (x - math.floor(x)) * 2.0 - 1.0
    return math.sin(2.0 * math.pi * p)


def _render_tone(
    duration_s: float,
    freq_start: float,
    freq_end: float | None = None,
    wave_type: str = "triangle",
    volume: float = 0.2,
    attack_s: float = 0.004,
    decay_s: float = 0.025,
) -> list[float]:
    n = max(1, int(SAMPLE_RATE * duration_s))
    f_end = freq_start if freq_end is None else freq_end
    out: list[float] = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        frac = i / max(1, n - 1)
        freq = freq_start + (f_end - freq_start) * frac
        phase += freq / SAMPLE_RATE
        env = 1.0
        if attack_s > 0 and t < attack_s:
            env = t / attack_s
        elif decay_s > 0 and (duration_s - t) < decay_s:
            env = max(0.0, (duration_s - t) / decay_s)
        # Gentle exponential tail
        env *= math.exp(-2.2 * frac) if wave_type != "square_soft" else math.exp(-1.8 * frac)
        out.append(_osc(wave_type, phase) * volume * env)
    return out


def _silence(duration_s: float) -> list[float]:
    return [0.0] * max(1, int(SAMPLE_RATE * duration_s))


def _mix(*tracks: list[float]) -> list[float]:
    length = max((len(tr) for tr in tracks), default=0)
    out = [0.0] * length
    for tr in tracks:
        for i, v in enumerate(tr):
            out[i] += v
    return out


def _write_wav(path: Path, samples: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".wav.tmp")
    with wave.open(str(tmp), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for s in samples:
            clamped = max(-0.95, min(0.95, s))
            frames += struct.pack("<h", int(clamped * 32767))
        wf.writeframes(bytes(frames))
    os.replace(tmp, path)


def build_sfx_map() -> dict[str, list[float]]:
    return {
        # Warm ascending 2-note 8-bit sparkle
        "fav_heart.wav": (
            _render_tone(0.075, 659.25, 698.46, "triangle", 0.22, 0.004, 0.025)
            + _render_tone(0.145, 987.77, 1046.50, "triangle", 0.24, 0.004, 0.07)
        ),
        # Soft short cartridge click (~45ms)
        "ui_tick.wav": _mix(
            _render_tone(0.045, 520.0, 290.0, "triangle", 0.16, 0.002, 0.028),
            _render_tone(0.018, 1200.0, 700.0, "noise", 0.035, 0.001, 0.012),
        ),
        # Crisp retro camera shutter blip
        "shutter.wav": (
            _mix(
                _render_tone(0.035, 1800.0, 620.0, "noise", 0.11, 0.002, 0.022),
                _render_tone(0.040, 880.0, 440.0, "triangle", 0.15, 0.002, 0.025),
            )
            + _silence(0.015)
            + _render_tone(0.035, 1320.0, 990.0, "sine", 0.11, 0.002, 0.025)
        ),
        # Rising 2-tone record start
        "record_start.wav": (
            _render_tone(0.065, 440.0, 466.16, "square_soft", 0.14, 0.004, 0.02)
            + _silence(0.012)
            + _render_tone(0.095, 659.25, 659.25, "square_soft", 0.16, 0.004, 0.045)
        ),
        # Falling 2-tone record stop
        "record_stop.wav": (
            _render_tone(0.065, 659.25, 622.25, "square_soft", 0.14, 0.004, 0.02)
            + _silence(0.012)
            + _render_tone(0.11, 392.0, 349.23, "triangle", 0.18, 0.004, 0.06)
        ),
        # Short low 2-note cartridge buzz for auth failure
        "auth_fail.wav": (
            _render_tone(0.085, 220.0, 196.0, "square_soft", 0.17, 0.003, 0.025)
            + _silence(0.022)
            + _render_tone(0.125, 164.81, 130.81, "square_soft", 0.19, 0.003, 0.055)
        ),
        # Crisp retro latch down (lock)
        "lock.wav": (
            _render_tone(0.055, 587.33, 523.25, "triangle", 0.16, 0.003, 0.02)
            + _silence(0.012)
            + _render_tone(0.09, 329.63, 261.63, "triangle", 0.18, 0.003, 0.045)
        ),
        # Crisp retro latch up (unlock)
        "unlock.wav": (
            _render_tone(0.055, 392.0, 440.0, "triangle", 0.16, 0.003, 0.02)
            + _silence(0.012)
            + _render_tone(0.11, 587.33, 659.25, "triangle", 0.18, 0.003, 0.055)
        ),
        # Cozy 4-note chiptune fanfare (Pomodoro done)
        "timer_done.wav": (
            _render_tone(0.085, 523.25, 523.25, "triangle", 0.20, 0.004, 0.025)
            + _silence(0.012)
            + _render_tone(0.085, 659.25, 659.25, "triangle", 0.21, 0.004, 0.025)
            + _silence(0.012)
            + _render_tone(0.085, 783.99, 783.99, "triangle", 0.22, 0.004, 0.025)
            + _silence(0.012)
            + _render_tone(0.24, 1046.50, 1046.50, "triangle", 0.23, 0.005, 0.14)
        ),
        # Warm short RPG victory cadence (Boss Arena exit)
        "arena_exit.wav": (
            _render_tone(0.075, 440.0, 440.0, "square_soft", 0.14, 0.004, 0.02)
            + _silence(0.015)
            + _render_tone(0.075, 554.37, 554.37, "square_soft", 0.15, 0.004, 0.02)
            + _silence(0.015)
            + _render_tone(0.095, 659.25, 659.25, "square_soft", 0.16, 0.004, 0.03)
            + _silence(0.018)
            + _render_tone(0.28, 880.0, 880.0, "triangle", 0.22, 0.005, 0.18)
        ),
    }


def generate_all(out_dir: Path | None = None, overwrite: bool = False) -> list[Path]:
    if out_dir is None:
        out_dir = Path(__file__).resolve().parents[2] / "assets" / "pixel" / "sfx"
    written: list[Path] = []
    for name, samples in build_sfx_map().items():
        target = out_dir / name
        if target.exists() and not overwrite:
            continue
        _write_wav(target, samples)
        written.append(target)
    return written


if __name__ == "__main__":
    created = generate_all()
    print(f"Generated {len(created)} SFX files.")
