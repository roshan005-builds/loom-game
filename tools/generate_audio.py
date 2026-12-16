"""Generate 5 organic foley OGG clips + optional -18 dB loom-hum drone.

Uses physical-modeling style damped wooden resonances and filtered friction noise
exported at 44.1 kHz mono OGG via ffmpeg so they feel dry and recorded, not synth.
"""

import math
import random
import subprocess
import tempfile
import wave
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SFX_DIR = ROOT / "loom" / "assets" / "sfx"
SR = 44100


def write_wav(path: Path, samples: list[float]):
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        frames = bytearray()
        for s in samples:
            val = max(-1.0, min(1.0, s))
            frames.extend(struct.pack("<h", int(val * 32767)))
        wf.writeframes(bytes(frames))


def to_ogg(wav_path: Path, ogg_path: Path):
    subprocess.run(
        [
            "ffmpeg", "-y", "-v", "error",
            "-i", str(wav_path),
            "-ac", "1", "-ar", str(SR),
            "-c:a", "libvorbis", "-q:a", "4",
            str(ogg_path),
        ],
        check=True,
    )


def gen_wood_tap(duration_s: float, base_freq: float, damp: float, seed: int) -> list[float]:
    rng = random.Random(seed)
    n = int(SR * duration_s)
    out = []
    # Multiple inharmonic wooden body modes + brief transient click
    modes = [
        (base_freq, 0.55, damp),
        (base_freq * 1.62, 0.28, damp * 1.4),
        (base_freq * 2.41, 0.14, damp * 2.1),
    ]
    for i in range(n):
        t = i / SR
        env_click = math.exp(-t * 240.0)
        click = (rng.random() * 2.0 - 1.0) * 0.35 * env_click
        body = 0.0
        for f, amp, d in modes:
            body += amp * math.sin(2.0 * math.pi * f * t) * math.exp(-t * d)
        # Soft attack 2ms
        att = min(1.0, t / 0.002)
        out.append((click + body) * att * 0.75)
    return out


def gen_thread_snap(duration_s: float = 0.060) -> list[float]:
    # Tiny dry "pshh" friction burst (band-limited noise)
    rng = random.Random(501)
    n = int(SR * duration_s)
    out = []
    prev = 0.0
    for i in range(n):
        t = i / SR
        white = rng.random() * 2.0 - 1.0
        # Simple high-pass feel by differencing smoothed noise
        hp = white - 0.65 * prev
        prev = white
        env = math.sin(math.pi * min(1.0, t / duration_s)) ** 0.7 * math.exp(-t * 32.0)
        out.append(hp * env * 0.38)
    return out


def gen_loom_creak(duration_s: float = 0.400) -> list[float]:
    # Low slow wooden stick-slip creak (95-145 Hz pitch glide + micro-pulses)
    rng = random.Random(502)
    n = int(SR * duration_s)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        # Stick-slip rate slows down toward end
        freq = 138.0 - 42.0 * (t / duration_s) + 8.0 * math.sin(2.0 * math.pi * 11.0 * t)
        phase += 2.0 * math.pi * freq / SR
        # Sawtooth-like wood friction + low body resonance
        slip = math.sin(phase) + 0.45 * math.sin(2.0 * phase) + 0.2 * math.sin(3.0 * phase)
        flutter = 0.65 + 0.35 * math.sin(2.0 * math.pi * 19.0 * t)
        grain = (rng.random() * 2.0 - 1.0) * 0.05
        env = math.sin(math.pi * (t / duration_s)) ** 0.6
        out.append((slip * flutter * 0.28 + grain) * env)
    return out


def gen_swatch_turn(duration_s: float = 0.200) -> list[float]:
    # Soft paper/fabric slide
    rng = random.Random(503)
    n = int(SR * duration_s)
    out = []
    lp1, lp2 = 0.0, 0.0
    for i in range(n):
        t = i / SR
        w = rng.random() * 2.0 - 1.0
        lp1 = 0.78 * lp1 + 0.22 * w
        lp2 = 0.85 * lp2 + 0.15 * lp1
        band = lp1 - lp2 * 0.6
        env = math.sin(math.pi * (t / duration_s)) ** 1.1
        out.append(band * env * 0.55)
    return out


def gen_loom_hum(duration_s: float = 3.0) -> list[float]:
    # Sustained low loom-hum drone at -18 dB (~0.125 peak), seamless loop
    rng = random.Random(504)
    n = int(SR * duration_s)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        # Exact integer cycles over 3.0 s for clickless loop
        f1 = 55.0   # 165 cycles
        f2 = 110.0  # 330 cycles
        tone = 0.65 * math.sin(2.0 * math.pi * f1 * t) + 0.35 * math.sin(2.0 * math.pi * f2 * t)
        w = rng.random() * 2.0 - 1.0
        lp = 0.96 * lp + 0.04 * w
        # -18 dB ~ 0.125 amplitude
        out.append((tone * 0.09 + lp * 0.035))
    return out


def main():
    SFX_DIR.mkdir(parents=True, exist_ok=True)
    clips = {
        "thread_thock": gen_wood_tap(0.080, 310.0, 48.0, 11),
        "thread_snap": gen_thread_snap(0.060),
        "loom_creak": gen_loom_creak(0.400),
        "swatch_turn": gen_swatch_turn(0.200),
        "peg_tap": gen_wood_tap(0.050, 220.0, 72.0, 22),
        "loom_hum": gen_loom_hum(3.0),
    }
    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        for name, samples in clips.items():
            wav_p = tmp / f"{name}.wav"
            ogg_p = SFX_DIR / f"{name}.ogg"
            write_wav(wav_p, samples)
            to_ogg(wav_p, ogg_p)

    total_kb = sum(p.stat().st_size for p in SFX_DIR.glob("*.ogg")) / 1024.0
    print(f"Generated {len(clips)} OGG clips. Total SFX size: {total_kb:.1f} KB")


if __name__ == "__main__":
    main()
