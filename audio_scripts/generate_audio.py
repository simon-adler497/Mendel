"""
Prozeduraler Audio-Generator für 'Mendels Kreaturen' (Klasse 8-10, Realschule).
Erzeugt dezente, freundliche, kompakte 16-Bit-PCM-WAV-Dateien (22050 Hz, Mono)
nach godot_project/assets/audio/. Benötigt nur Python-Standardbibliothek.
"""

import math
import os
import random
import struct
import wave

SAMPLE_RATE = 22050
OUT_DIR = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "godot_project", "assets", "audio")
)


def write_wav(filename: str, samples: list[float]) -> str:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, filename)
    clamped = [max(-1.0, min(1.0, s)) for s in samples]
    frames = struct.pack("<" + "h" * len(clamped), *[int(s * 32767.0) for s in clamped])
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(frames)
    size_kb = os.path.getsize(path) / 1024.0
    print(f"[wav] {filename:28s} | {len(samples) / SAMPLE_RATE:4.2f}s | {size_kb:6.1f} KB")
    return path


def env_ad(t: float, attack: float, duration: float, power: float = 2.0) -> float:
    if t < 0.0 or t > duration:
        return 0.0
    if attack > 0.0 and t < attack:
        return t / attack
    rem = max(0.0, 1.0 - (t - attack) / max(1e-6, duration - attack))
    return rem ** power


def gen_ui_click() -> list[float]:
    dur = 0.055
    n = int(dur * SAMPLE_RATE)
    out = []
    for i in range(n):
        t = i / SAMPLE_RATE
        e = env_ad(t, 0.003, dur, 2.8)
        f = 720.0 - 260.0 * (t / dur)
        s = math.sin(2.0 * math.pi * f * t) * 0.7 + math.sin(2.0 * math.pi * f * 2.0 * t) * 0.25
        out.append(s * e * 0.34)
    return out


def gen_select_pop() -> list[float]:
    dur = 0.115
    n = int(dur * SAMPLE_RATE)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        e = env_ad(t, 0.006, dur, 2.2)
        f = 330.0 + 310.0 * (t / dur) ** 0.75
        phase += 2.0 * math.pi * f / SAMPLE_RATE
        s = math.sin(phase) * 0.8 + math.sin(phase * 2.0) * 0.15
        out.append(s * e * 0.38)
    return out


def gen_plush_bounce() -> list[float]:
    dur = 0.17
    n = int(dur * SAMPLE_RATE)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        e = env_ad(t, 0.008, dur, 1.8)
        f = 230.0 + 130.0 * math.sin(math.pi * min(1.0, t / 0.11))
        phase += 2.0 * math.pi * f / SAMPLE_RATE
        # Weicher Dreieck+Sinus-Plüschklang
        tri = (2.0 / math.pi) * math.asin(math.sin(phase))
        s = math.sin(phase) * 0.72 + tri * 0.28
        out.append(s * e * 0.36)
    return out


def gen_egg_crack() -> list[float]:
    rng = random.Random(42)
    dur = 0.20
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    # Zwei kurze, sanfte Schalen-Knackser bei t=0.01 und t=0.095
    clicks = [(0.008, 0.045, 1.0), (0.095, 0.065, 0.82)]
    prev = 0.0
    for start, length, amp in clicks:
        s_idx = int(start * SAMPLE_RATE)
        e_idx = min(n, int((start + length) * SAMPLE_RATE))
        for i in range(s_idx, e_idx):
            t = (i - s_idx) / SAMPLE_RATE
            e = env_ad(t, 0.002, length, 3.2)
            white = rng.uniform(-1.0, 1.0)
            hp = white - 0.65 * prev
            prev = white
            tone = math.sin(2.0 * math.pi * (1450.0 - 500.0 * t / length) * t)
            out[i] += (hp * 0.55 + tone * 0.45) * e * amp * 0.38
    return out


def gen_egg_hatch() -> list[float]:
    dur = 0.46
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    notes = [(0.00, 523.25), (0.075, 659.25), (0.15, 783.99), (0.225, 1046.50)]
    for start, freq in notes:
        s_idx = int(start * SAMPLE_RATE)
        note_dur = 0.22
        e_idx = min(n, int((start + note_dur) * SAMPLE_RATE))
        for i in range(s_idx, e_idx):
            t = (i - s_idx) / SAMPLE_RATE
            e = env_ad(t, 0.006, note_dur, 2.2)
            s = (
                math.sin(2.0 * math.pi * freq * t) * 0.72
                + math.sin(2.0 * math.pi * freq * 2.0 * t) * 0.20
                + math.sin(2.0 * math.pi * freq * 3.0 * t) * 0.06
            )
            out[i] += s * e * 0.28
    return out


def gen_predict_chime() -> list[float]:
    dur = 0.28
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    notes = [(0.00, 392.00), (0.085, 493.88)]
    for start, freq in notes:
        s_idx = int(start * SAMPLE_RATE)
        note_dur = 0.19
        e_idx = min(n, int((start + note_dur) * SAMPLE_RATE))
        for i in range(s_idx, e_idx):
            t = (i - s_idx) / SAMPLE_RATE
            e = env_ad(t, 0.008, note_dur, 2.3)
            s = math.sin(2.0 * math.pi * freq * t) * 0.8 + math.sin(2.0 * math.pi * freq * 2.0 * t) * 0.15
            out[i] += s * e * 0.28
    return out


def gen_predict_correct() -> list[float]:
    dur = 0.36
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    notes = [(0.00, 659.25), (0.10, 880.00)]
    for start, freq in notes:
        s_idx = int(start * SAMPLE_RATE)
        note_dur = 0.25
        e_idx = min(n, int((start + note_dur) * SAMPLE_RATE))
        for i in range(s_idx, e_idx):
            t = (i - s_idx) / SAMPLE_RATE
            e = env_ad(t, 0.006, note_dur, 2.1)
            s = math.sin(2.0 * math.pi * freq * t) * 0.75 + math.sin(2.0 * math.pi * freq * 2.0 * t) * 0.20
            out[i] += s * e * 0.30
    return out


def gen_star_jingle() -> list[float]:
    dur = 0.90
    n = int(dur * SAMPLE_RATE)
    out = [0.0] * n
    notes = [
        (0.00, 523.25, 0.28),
        (0.11, 659.25, 0.28),
        (0.22, 783.99, 0.30),
        (0.34, 1046.50, 0.54),
        (0.34, 783.99, 0.50),
    ]
    for start, freq, note_dur in notes:
        s_idx = int(start * SAMPLE_RATE)
        e_idx = min(n, int((start + note_dur) * SAMPLE_RATE))
        for i in range(s_idx, e_idx):
            t = (i - s_idx) / SAMPLE_RATE
            e = env_ad(t, 0.008, note_dur, 2.0)
            s = (
                math.sin(2.0 * math.pi * freq * t) * 0.68
                + math.sin(2.0 * math.pi * freq * 2.0 * t) * 0.20
                + math.sin(2.0 * math.pi * freq * 3.0 * t) * 0.07
            )
            out[i] += s * e * 0.24
    return out


def gen_ambience_meadow_lab() -> list[float]:
    """Sehr ruhige, nahtlos loopbare 6-Sekunden-Labor-Wiesen-Atmosphäre."""
    rng = random.Random(108)
    dur = 6.0
    n = int(dur * SAMPLE_RATE)
    raw = [0.0] * n

    # Sanftes tiefpassgefiltertes Wiesen-Lüftchen (periodisch geglättet)
    b0 = b1 = b2 = 0.0
    noise = [rng.uniform(-1.0, 1.0) for _ in range(n)]
    # Zwei Durchläufe für sauberes Wrap-Around-Looping
    for _pass in range(2):
        for i in range(n):
            w = noise[i]
            b0 = 0.992 * b0 + 0.008 * w
            b1 = 0.975 * b1 + 0.025 * b0
            b2 = 0.960 * b2 + 0.040 * b1
            if _pass == 1:
                sway = 0.65 + 0.35 * math.sin(2.0 * math.pi * i / n)
                raw[i] = b2 * 0.42 * sway

    # Ganz warmer, extrem leiser Labor-Klangteppich (C-Dur-Quinte ganz tief & leise)
    for i in range(n):
        t = i / SAMPLE_RATE
        # Exakt ganzzahlige Perioden in 6.0s für nahtlosen Loop
        pad = (
            math.sin(2.0 * math.pi * (131.0 / 1.0) * t) * 0.012
            + math.sin(2.0 * math.pi * (196.5) * t) * 0.008
        ) * (0.7 + 0.3 * math.sin(2.0 * math.pi * t / dur))
        raw[i] += pad

    # Zwei sehr dezente, entfernte Vogel-Zwitscherer
    chirps = [(1.4, 2150.0, 0.09), (1.54, 2420.0, 0.08), (4.2, 1980.0, 0.11)]
    for start, base_f, cdur in chirps:
        s_idx = int(start * SAMPLE_RATE)
        e_idx = min(n, int((start + cdur) * SAMPLE_RATE))
        phase = 0.0
        for i in range(s_idx, e_idx):
            t = (i - s_idx) / SAMPLE_RATE
            e = math.sin(math.pi * t / cdur) ** 2
            f = base_f + 340.0 * math.sin(math.pi * t / cdur)
            phase += 2.0 * math.pi * f / SAMPLE_RATE
            raw[i] += math.sin(phase) * e * 0.022

    return raw


def main() -> None:
    print(f"Generiere Audio-Dateien nach: {OUT_DIR}")
    write_wav("ui_click.wav", gen_ui_click())
    write_wav("select_pop.wav", gen_select_pop())
    write_wav("plush_bounce.wav", gen_plush_bounce())
    write_wav("egg_crack.wav", gen_egg_crack())
    write_wav("egg_hatch.wav", gen_egg_hatch())
    write_wav("predict_chime.wav", gen_predict_chime())
    write_wav("predict_correct.wav", gen_predict_correct())
    write_wav("star_jingle.wav", gen_star_jingle())
    write_wav("ambience_meadow_lab.wav", gen_ambience_meadow_lab())
    print("Fertig: 9 WAV-Dateien erzeugt.")


if __name__ == "__main__":
    main()
