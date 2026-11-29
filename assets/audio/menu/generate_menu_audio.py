"""Gera os efeitos sonoros de UI e a musica tema original do Menu Principal de Pack Shift Rivals.
100% original (sintese limpa em Python, 44.1 kHz, 16-bit PCM WAV, normalizado com headroom, zero clipping).

Uso:
  python assets/audio/menu/generate_menu_audio.py
"""

from pathlib import Path
import math
import random
import struct
import wave

OUT_DIR = Path(__file__).resolve().parent
SR = 44100


def write_wav_mono(path: Path, samples: list[float], peak_db: float = -3.0) -> None:
    peak = max((abs(s) for s in samples), default=1.0)
    target = 10.0 ** (peak_db / 20.0)
    scale = (target / peak) if peak > 1e-6 else 1.0
    raw = bytearray(len(samples) * 2)
    for i, s in enumerate(samples):
        v = max(-1.0, min(1.0, s * scale))
        struct.pack_into("<h", raw, i * 2, int(round(v * 32767.0)))
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(bytes(raw))
    print(f"Wrote {path.name} ({len(samples)/SR*1000:.0f} ms, peak {peak_db:.1f} dBFS)")


def write_wav_stereo(path: Path, left: list[float], right: list[float], peak_db: float = -4.5) -> None:
    peak = max(max((abs(s) for s in left), default=1.0), max((abs(s) for s in right), default=1.0))
    target = 10.0 ** (peak_db / 20.0)
    scale = (target / peak) if peak > 1e-6 else 1.0
    n = min(len(left), len(right))
    raw = bytearray(n * 4)
    for i in range(n):
        vl = max(-1.0, min(1.0, left[i] * scale))
        vr = max(-1.0, min(1.0, right[i] * scale))
        struct.pack_into("<hh", raw, i * 4, int(round(vl * 32767.0)), int(round(vr * 32767.0)))
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(bytes(raw))
    print(f"Wrote {path.name} ({n/SR:.2f} s stereo, peak {peak_db:.1f} dBFS)")


def synth_ui_select() -> list[float]:
    """Clique mecanico delicado (~85 ms): toque tatil suave + harmonico cristalino discreto."""
    dur = 0.085
    n = int(SR * dur)
    rng = random.Random(101)
    out = [0.0] * n
    lp = 0.0
    for i in range(n):
        t = i / SR
        # Transiente mecanico bem curto (12 ms)
        noise = rng.uniform(-1.0, 1.0)
        lp += 0.28 * (noise - lp)
        click_env = math.exp(-t * 240.0)
        click = lp * click_env * 0.45

        # Corpo tonal marimba/switch limpo (880 -> 1120 Hz)
        freq = 880.0 + 240.0 * (1.0 - math.exp(-t * 90.0))
        tone_env = min(1.0, t / 0.003) * math.exp(-t * 42.0)
        tone = (
            math.sin(2.0 * math.pi * freq * t) * 0.72
            + math.sin(2.0 * math.pi * freq * 2.0 * t) * 0.18
        ) * tone_env
        fade_out = 1.0 if i < n - 300 else (n - i) / 300.0
        out[i] = (click + tone) * fade_out
    return out


def synth_ui_confirm() -> list[float]:
    """Engate de marcha estilizado (~185 ms): click mecanico duplo + acorde quente de confirmacao."""
    dur = 0.185
    n = int(SR * dur)
    rng = random.Random(202)
    out = [0.0] * n
    lp = 0.0
    for i in range(n):
        t = i / SR
        # 1o engate mecanico em t=0.0s, 2o encaixe em t=0.048s
        noise = rng.uniform(-1.0, 1.0)
        lp += 0.22 * (noise - lp)
        c1 = math.exp(-t * 220.0) * 0.50
        c2 = math.exp(-max(0.0, t - 0.048) * 190.0) * 0.65 if t >= 0.048 else 0.0
        mech = lp * (c1 + c2)

        # Corpo grave do engate (190 Hz -> 260 Hz)
        thump_env = math.exp(-t * 45.0)
        thump = math.sin(2.0 * math.pi * (185.0 + 75.0 * min(1.0, t / 0.05)) * t) * thump_env * 0.38

        # Confirmacao musical agradavel (quinta justa E5 -> B5)
        n1 = math.sin(2.0 * math.pi * 659.25 * t) * math.exp(-t * 20.0) * 0.42
        n2 = 0.0
        if t >= 0.045:
            t2 = t - 0.045
            env2 = min(1.0, t2 / 0.006) * math.exp(-t2 * 16.0)
            n2 = (
                math.sin(2.0 * math.pi * 987.77 * t2) * 0.55
                + math.sin(2.0 * math.pi * 1318.51 * t2) * 0.22
            ) * env2

        fade_out = 1.0 if i < n - 600 else (n - i) / 600.0
        out[i] = (mech + thump + n1 + n2) * fade_out
    return out


def synth_ui_back() -> list[float]:
    """Dois tons descendentes suaves (~125 ms)."""
    dur = 0.125
    n = int(SR * dur)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        s = 0.0
        # Tom 1: G5 (784 Hz)
        env1 = min(1.0, t / 0.004) * math.exp(-t * 32.0)
        s += math.sin(2.0 * math.pi * 783.99 * t) * env1 * 0.55
        # Tom 2: D5 (587 Hz) a partir de 46 ms
        if t >= 0.046:
            t2 = t - 0.046
            env2 = min(1.0, t2 / 0.005) * math.exp(-t2 * 24.0)
            s += (math.sin(2.0 * math.pi * 587.33 * t2) * 0.65 + math.sin(2.0 * math.pi * 293.66 * t2) * 0.2) * env2
        fade_out = 1.0 if i < n - 400 else (n - i) / 400.0
        out[i] = s * fade_out
    return out


def synth_ui_error() -> list[float]:
    """Toque grave discreto e educado (~195 ms), sem buzina agressiva."""
    dur = 0.195
    n = int(SR * dur)
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        s = 0.0
        # Dois toques graves suaves (175 Hz -> 135 Hz)
        e1 = min(1.0, t / 0.006) * math.exp(-t * 28.0)
        s += (math.sin(2.0 * math.pi * 175.0 * t) * 0.7 + math.sin(2.0 * math.pi * 350.0 * t) * 0.18) * e1
        if t >= 0.075:
            t2 = t - 0.075
            e2 = min(1.0, t2 / 0.006) * math.exp(-t2 * 20.0)
            s += (math.sin(2.0 * math.pi * 138.0 * t2) * 0.8 + math.sin(2.0 * math.pi * 276.0 * t2) * 0.14) * e2
        fade_out = 1.0 if i < n - 500 else (n - i) / 500.0
        out[i] = s * fade_out
    return out


def synth_ui_transition() -> list[float]:
    """Whoosh curto e fluido (~400 ms) para a varredura de bandeira quadriculada em tela cheia."""
    dur = 0.40
    n = int(SR * dur)
    rng = random.Random(505)
    out = [0.0] * n
    lp1 = 0.0
    lp2 = 0.0
    for i in range(n):
        t = i / SR
        u = t / dur
        # Envelope em arco suave (sobe rapido, desliza, some limpo)
        env = math.sin(math.pi * u) ** 1.4
        # Ruido filtrado com frequencia de corte varrendo (efeito bandeira/vento)
        cutoff = 0.04 + 0.24 * math.sin(math.pi * u)
        noise = rng.uniform(-1.0, 1.0)
        lp1 += cutoff * (noise - lp1)
        lp2 += (cutoff * 0.7) * (lp1 - lp2)
        band = (lp1 - lp2) * 2.2

        # Corpo grave sutil de passagem
        sub_freq = 110.0 + 180.0 * u
        sub = math.sin(2.0 * math.pi * sub_freq * t) * (math.sin(math.pi * u) ** 2.0) * 0.24
        out[i] = (band * env * 0.9 + sub)
    return out


def synth_cafe_menu_theme() -> tuple[list[float], list[float]]:
    """Musica original acolhedora do Rivals Cafe (loop matematicamente perfeito de 8 compassos a 96 BPM = 20.0 s).
    Piano eletrico quente (Rhodes-like) + baixo acustico suave + pulso de escovinha + melodia leve.
    """
    bpm = 96.0
    beat_sec = 60.0 / bpm  # 0.625 s por tempo
    beats_total = 32       # 8 compassos de 4/4 -> exatamente 20.000 s!
    dur = beats_total * beat_sec
    n = int(round(SR * dur))
    left = [0.0] * n
    right = [0.0] * n

    def add_epiano_note(start_beat: float, len_beats: float, freq: float, amp: float, pan: float = 0.0) -> None:
        i0 = int(start_beat * beat_sec * SR)
        ln = int(len_beats * beat_sec * SR)
        gl = math.sqrt(0.5 * (1.0 - pan))
        gr = math.sqrt(0.5 * (1.0 + pan))
        for k in range(ln):
            idx = (i0 + k) % n
            t = k / SR
            u = k / max(1, ln)
            atk = min(1.0, t / 0.014)
            dec = math.exp(-t * 1.65)
            rel = 1.0 if u < 0.85 else (1.0 - u) / 0.15
            env = atk * dec * rel
            # Timbre quente estilo piano eletrico com leve tremolo e tine suave
            tine = math.sin(2.0 * math.pi * freq * 3.0 * t) * math.exp(-t * 14.0) * 0.16
            body = (
                math.sin(2.0 * math.pi * freq * t) * 0.78
                + math.sin(2.0 * math.pi * freq * 2.0 * t) * 0.18 * math.exp(-t * 3.0)
            )
            trem = 1.0 + 0.06 * math.sin(2.0 * math.pi * 4.2 * t)
            s = (body + tine) * env * trem * amp
            left[idx] += s * gl
            right[idx] += s * gr

    def add_bass_note(start_beat: float, len_beats: float, freq: float, amp: float) -> None:
        i0 = int(start_beat * beat_sec * SR)
        ln = int(len_beats * beat_sec * SR)
        for k in range(ln):
            idx = (i0 + k) % n
            t = k / SR
            u = k / max(1, ln)
            env = min(1.0, t / 0.012) * math.exp(-t * 2.2) * (1.0 if u < 0.88 else (1.0 - u) / 0.12)
            s = (math.sin(2.0 * math.pi * freq * t) * 0.82 + math.sin(2.0 * math.pi * freq * 2.0 * t) * 0.18) * env * amp
            left[idx] += s * 0.72
            right[idx] += s * 0.72

    def add_bell_note(start_beat: float, len_beats: float, freq: float, amp: float, pan: float = 0.0) -> None:
        i0 = int(start_beat * beat_sec * SR)
        ln = int(len_beats * beat_sec * SR)
        gl = math.sqrt(0.5 * (1.0 - pan))
        gr = math.sqrt(0.5 * (1.0 + pan))
        for k in range(ln):
            idx = (i0 + k) % n
            t = k / SR
            env = min(1.0, t / 0.008) * math.exp(-t * 4.2)
            s = (
                math.sin(2.0 * math.pi * freq * t) * 0.75
                + math.sin(2.0 * math.pi * freq * 2.0 * t) * 0.25 * math.exp(-t * 6.0)
            ) * env * amp
            left[idx] += s * gl
            right[idx] += s * gr

    # Progressao aconchegante de cafe: Cmaj7 -> Am7 -> Dm9 -> G13 | Em7 -> A7 -> Dm9 -> G13
    chords = [
        # (beat, bass_hz, [chord_hzs])
        (0.0,  130.81, [261.63, 329.63, 392.00, 493.88]),  # Cmaj7
        (4.0,  110.00, [220.00, 261.63, 329.63, 392.00]),  # Am7
        (8.0,  146.83, [293.66, 349.23, 440.00, 523.25, 659.25]),  # Dm9
        (12.0, 98.00,  [246.94, 329.63, 349.23, 440.00]),  # G13
        (16.0, 164.81, [246.94, 293.66, 392.00, 493.88]),  # Em7
        (20.0, 110.00, [220.00, 277.18, 329.63, 392.00]),  # A7
        (24.0, 146.83, [293.66, 349.23, 440.00, 523.25]),  # Dm7
        (28.0, 98.00,  [246.94, 293.66, 349.23, 440.00]),  # G9
    ]

    for beat, bass_hz, freqs in chords:
        # Acorde principal no tempo 1 + resposta sincopada leve no tempo 2.5
        for idx_f, f in enumerate(freqs):
            pan = -0.25 + 0.5 * (idx_f / max(1, len(freqs) - 1))
            add_epiano_note(beat, 2.3, f, 0.14, pan)
            add_epiano_note(beat + 2.5, 1.4, f, 0.085, -pan)
        # Baixo quente no tempo 1 e passagem no tempo 3
        add_bass_note(beat, 1.85, bass_hz, 0.30)
        add_bass_note(beat + 2.0, 1.0, bass_hz * 1.498, 0.22)  # quinta
        add_bass_note(beat + 3.0, 0.9, bass_hz * 1.122, 0.18)

    # Motivo melodico leve e cativante (atmosfera de hobby/colecao)
    melody = [
        (0.5, 1.0, 659.25), (1.5, 0.75, 783.99), (2.25, 1.25, 987.77),
        (4.5, 1.0, 880.00), (5.5, 1.0, 783.99), (6.5, 1.25, 659.25),
        (8.5, 1.0, 698.46), (9.5, 0.75, 783.99), (10.25, 1.25, 880.00),
        (12.5, 1.5, 783.99), (14.5, 1.0, 659.25),
        (16.5, 1.0, 783.99), (17.5, 0.75, 987.77), (18.25, 1.25, 1046.50),
        (20.5, 1.0, 987.77), (21.5, 1.0, 880.00), (22.5, 1.25, 783.99),
        (24.5, 1.0, 698.46), (25.5, 0.75, 659.25), (26.25, 1.25, 587.33),
        (28.5, 1.5, 659.25), (30.5, 1.25, 587.33),
    ]
    for b, ln_b, hz in melody:
        add_bell_note(b, ln_b, hz, 0.14, 0.18)

    # Percussao de escovinha ultra-suave (shaker leve no contratempo)
    rng = random.Random(777)
    for b in range(beats_total * 2):
        start_i = int((b * 0.5) * beat_sec * SR)
        accent = 0.042 if (b % 2 == 1) else 0.018
        sh_len = int(0.055 * SR)
        prev = 0.0
        for k in range(sh_len):
            idx = (start_i + k) % n
            t = k / SR
            env = min(1.0, t / 0.005) * math.exp(-t * 55.0)
            wn = rng.uniform(-1.0, 1.0)
            hp = wn - prev * 0.82
            prev = wn
            s = hp * env * accent
            left[idx] += s * (0.85 if b % 2 == 0 else 0.55)
            right[idx] += s * (0.55 if b % 2 == 0 else 0.85)

    return left, right


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    write_wav_mono(OUT_DIR / "ui_select.wav", synth_ui_select(), peak_db=-4.5)
    write_wav_mono(OUT_DIR / "ui_confirm.wav", synth_ui_confirm(), peak_db=-3.0)
    write_wav_mono(OUT_DIR / "ui_back.wav", synth_ui_back(), peak_db=-4.0)
    write_wav_mono(OUT_DIR / "ui_error.wav", synth_ui_error(), peak_db=-4.0)
    write_wav_mono(OUT_DIR / "ui_transition.wav", synth_ui_transition(), peak_db=-3.5)
    l_ch, r_ch = synth_cafe_menu_theme()
    write_wav_stereo(OUT_DIR / "menu_cafe_theme.wav", l_ch, r_ch, peak_db=-6.0)


if __name__ == "__main__":
    main()
