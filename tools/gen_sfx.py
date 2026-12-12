#!/usr/bin/env python3
"""Gera os sons do Grand Kingdom (M10) por síntese, sem baixar nada.

Espadas, escudo, golpe no corpo, vento do golpe, flecha, cascos de cavalo,
gritos de guerra e a trompa. Tudo é original (feito aqui), então é do jogo.

Uso:  python3 tools/gen_sfx.py [pasta_saida]
Padrão: godot/assets/audio/sfx
Precisa só do numpy. A semente é fixa: rodar de novo gera os mesmos arquivos.
"""
import os
import sys
import wave

import numpy as np

SR = 44100
RNG = np.random.default_rng(1187)


# ---------------------------------------------------------------- utilidades

def t_axis(seconds):
    return np.arange(int(SR * seconds)) / SR


def env_exp(n, decay_s, attack_s=0.0005):
    t = np.arange(n) / SR
    a = np.clip(t / max(attack_s, 1e-6), 0.0, 1.0)
    return a * np.exp(-t / max(decay_s, 1e-6))


def noise(n):
    return RNG.standard_normal(n)


def band(x, lo, hi, soft=0.15):
    """Passa-faixa por FFT com bordas suaves (lo/hi em Hz)."""
    n = len(x)
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    g = np.ones_like(f)
    if lo > 0:
        g *= 1.0 / (1.0 + (lo / np.maximum(f, 1.0)) ** (2.0 / soft * 0.25))
    if hi < SR / 2:
        g *= 1.0 / (1.0 + (f / hi) ** (2.0 / soft * 0.25))
    return np.fft.irfft(spec * g, n)


def formant_gain(f, formants):
    """Envelope de vogal: soma de picos (freq, largura, ganho)."""
    g = np.zeros_like(f)
    for fc, bw, amp in formants:
        g += amp / (1.0 + ((f - fc) / (bw * 0.5)) ** 2)
    return g


def apply_formants(x, formants):
    n = len(x)
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    return np.fft.irfft(spec * formant_gain(f, formants), n)


def reverb(x, seconds=0.7, mix=0.25, bright=4000.0):
    n_ir = int(SR * seconds)
    ir = band(noise(n_ir), 150, bright) * np.exp(-np.arange(n_ir) / SR / (seconds / 5.0))
    ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
    out_n = len(x) + n_ir
    size = 1 << int(np.ceil(np.log2(out_n)))
    wet = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[:out_n]
    dry = np.concatenate([x, np.zeros(n_ir)])
    return dry * (1.0 - mix) + wet * mix * 0.6


def svf_bandpass(x, centers, q):
    """Passa-faixa de estado variável com centro que muda no tempo (para o vento)."""
    y = np.zeros_like(x)
    low = 0.0
    bp = 0.0
    for i in range(len(x)):
        fc = centers[i]
        f = 2.0 * np.sin(np.pi * min(fc, SR / 6.0) / SR)
        hp = x[i] - low - q * bp
        bp += f * hp
        low += f * bp
        y[i] = bp
    return y


def fade_tail(x, ms=12):
    n = min(len(x), int(SR * ms / 1000))
    x[-n:] *= np.linspace(1.0, 0.0, n)
    return x


def trim(x, threshold=0.0015):
    idx = np.where(np.abs(x) > threshold * np.max(np.abs(x)))[0]
    if len(idx) == 0:
        return x
    return fade_tail(x[: idx[-1] + 1].copy())


def normalize(x, peak_db=-2.0):
    peak = np.max(np.abs(x)) + 1e-9
    return x / peak * (10 ** (peak_db / 20.0))


def write(path, x, peak_db=-2.0):
    x = normalize(trim(x), peak_db)
    data = (np.clip(x, -1.0, 1.0) * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())


# ---------------------------------------------------------------- sons

def sword_clash(variant):
    """Lâmina contra lâmina: estalo brilhante + parciais metálicos inarmônicos."""
    dur = 1.1
    n = int(SR * dur)
    t = t_axis(dur)
    f0 = [1020.0, 1180.0, 905.0, 1290.0][variant % 4]
    ratios = [1.0, 2.32, 3.71, 5.18, 6.93, 8.47, 10.6]
    out = np.zeros(n)
    for k, r in enumerate(ratios):
        amp = 0.9 / (1.0 + k * 0.55)
        decay = 0.75 / (1.0 + k * 0.6)
        det = 1.0 + RNG.uniform(0.0015, 0.004)
        ph = RNG.uniform(0, 2 * np.pi)
        part = np.sin(2 * np.pi * f0 * r * t + ph) + 0.6 * np.sin(2 * np.pi * f0 * r * det * t + ph)
        out += amp * part * env_exp(n, decay, 0.0003)
    hit = band(noise(n), 2500, 9000) * env_exp(n, 0.005, 0.0002) * 1.1
    scrape_len = 0.05 + 0.03 * (variant % 2)
    scrape = band(noise(n), 2200, 7000) * env_exp(n, scrape_len, 0.002) * 0.5
    body = np.sin(2 * np.pi * 180 * t) * env_exp(n, 0.03) * 0.5
    return reverb(out * 0.5 + hit + scrape + body, 0.5, 0.18, 7000)


def shield_block(variant):
    """Madeira do escudo: baque grave e curto com um tinido da bossa."""
    dur = 0.5
    n = int(SR * dur)
    t = t_axis(dur)
    base = [150.0, 172.0, 138.0][variant % 3]
    out = np.zeros(n)
    for r, a, d in [(1.0, 1.0, 0.09), (2.07, 0.6, 0.06), (3.4, 0.35, 0.04), (5.1, 0.2, 0.025)]:
        out += a * np.sin(2 * np.pi * base * r * t) * env_exp(n, d, 0.0008)
    knock = band(noise(n), 200, 1800) * env_exp(n, 0.035, 0.0005) * 1.4
    clink = np.sin(2 * np.pi * 2650 * t) * env_exp(n, 0.06) * 0.12
    return reverb(out + knock + clink, 0.35, 0.15, 3000)


def body_hit(variant):
    """Golpe que entra: baque surdo, pano e um estalo seco."""
    dur = 0.45
    n = int(SR * dur)
    t = t_axis(dur)
    f = 85.0 - 30.0 * t / dur
    thump = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(n, 0.09, 0.001) * 1.3
    flesh = band(noise(n), 120, 900) * env_exp(n, 0.05, 0.001) * 1.2
    cloth = band(noise(n), 1500, 6000) * env_exp(n, 0.018, 0.0005) * (0.35 + 0.15 * variant)
    return thump + flesh + cloth


def swing(variant, lo=350.0, hi=1600.0, dur=0.32):
    """Vento do golpe: ruído com faixa que sobe e desce."""
    n = int(SR * dur)
    p = np.linspace(0.0, 1.0, n)
    centers = lo + (hi - lo) * np.sin(np.pi * p) ** 1.5 * (0.9 + 0.1 * variant)
    x = svf_bandpass(noise(n) * 0.5, centers, 0.55)
    envl = np.sin(np.pi * p) ** 2
    return band(x * envl, lo * 0.4, hi * 1.8)


def arrow(variant):
    return swing(variant, 900.0, 3400.0, 0.24)


def hoof(variant):
    """Casco na terra batida: baque grave, estalo do casco e areia."""
    dur = 0.3
    n = int(SR * dur)
    t = t_axis(dur)
    f0 = [105.0, 118.0, 96.0, 126.0][variant % 4]
    thump = np.sin(2 * np.pi * f0 * t) * env_exp(n, 0.045, 0.0015) * 1.2
    clack = band(noise(n), 700, 2200) * env_exp(n, 0.01, 0.0004) * (0.4 + 0.06 * variant)
    grit = band(noise(n), 2000, 6000) * env_exp(n, 0.025, 0.002) * 0.07
    return thump + clack + grit


def _glottal(n, f0_curve):
    """Fonte de voz: soma de harmônicos com queda (como uma garganta)."""
    phase = 2 * np.pi * np.cumsum(f0_curve) / SR
    out = np.zeros(n)
    for h in range(1, 26):
        out += np.sin(h * phase) / (h ** 1.15)
    return out


VOWELS = {
    "a": [(760, 130, 1.0), (1180, 140, 0.55), (2500, 200, 0.22)],
    "o": [(520, 110, 1.0), (880, 120, 0.5), (2450, 200, 0.12)],
    "u": [(330, 90, 1.0), (760, 120, 0.35), (2300, 220, 0.08)],
    "e": [(560, 110, 1.0), (1750, 150, 0.45), (2550, 200, 0.2)],
}


def voice(dur, f0, vowels, rise=1.18, rasp=0.25, hurrah=False):
    """Um homem gritando: tom sobe, vogal muda (ex.: "o" → "a"), rouquidão."""
    n = int(SR * dur)
    p = np.linspace(0.0, 1.0, n)
    contour = 1.0 + (rise - 1.0) * np.clip(p / 0.25, 0, 1) - 0.12 * np.clip((p - 0.7) / 0.3, 0, 1)
    vib = 1.0 + 0.012 * np.sin(2 * np.pi * RNG.uniform(4.5, 6.5) * p * dur)
    jitter = 1.0 + 0.01 * band(noise(n), 0, 30)
    f0c = f0 * contour * vib * jitter
    src = _glottal(n, f0c) + rasp * band(noise(n), 300, 5000)
    parts = [apply_formants(src, VOWELS[v]) for v in vowels]
    if len(parts) == 1:
        x = parts[0]
    else:
        w = np.clip((p - 0.12) / 0.2, 0, 1)
        x = parts[0] * (1 - w) + parts[1] * w
    att = np.clip(p * dur / 0.06, 0, 1)
    rel = np.clip((1.0 - p) * dur / 0.25, 0, 1)
    amp = att * rel * (0.85 + 0.15 * np.sin(np.pi * p))
    if hurrah:
        # "hu-RRA": um corte curto entre as duas sílabas e o "rr" vibrando.
        gap = 1.0 - 0.85 * np.exp(-((p - 0.28) / 0.04) ** 2)
        trill = 1.0 - 0.35 * (np.sin(2 * np.pi * 26 * p * dur) > 0) * np.exp(-((p - 0.36) / 0.05) ** 2)
        amp *= gap * trill
    return x * amp


def war_cry(variant):
    """Grito de guerra de uma tropa: muitas vozes que entram juntas, com eco."""
    total = 2.6
    n = int(SR * total)
    out = np.zeros(n)
    voices = 16
    for i in range(voices):
        f0 = RNG.uniform(105, 185) if variant != 1 else RNG.uniform(130, 215)
        dur = RNG.uniform(1.35, 1.95)
        start = RNG.uniform(0.0, 0.3)
        vow = ["o", "a"] if variant == 0 else (["u", "a"] if variant == 1 else ["u", "a"])
        v = voice(dur, f0, vow, rise=RNG.uniform(1.1, 1.3), rasp=RNG.uniform(0.15, 0.45),
                  hurrah=(variant == 2))
        s = int(start * SR)
        e = min(n, s + len(v))
        out[s:e] += v[: e - s] * RNG.uniform(0.6, 1.0)
    rumble = band(noise(n), 60, 400) * np.clip(np.linspace(0, 1, n) * 4, 0, 1) * np.linspace(1, 0.2, n) * 0.6
    return reverb(out + rumble * np.max(np.abs(out)) * 0.15, 1.1, 0.35, 3500)


def horn(variant):
    """Trompa de guerra: metal grave que abre o brilho com o sopro."""
    dur = 2.4 if variant == 0 else 1.5
    n = int(SR * dur)
    p = np.linspace(0.0, 1.0, n)
    f0 = 146.8 if variant == 0 else 110.0
    glide = 2 ** (-1.2 / 12 * np.exp(-p * dur / 0.09))
    vib = 1.0 + 0.004 * np.sin(2 * np.pi * 5.2 * p * dur) * np.clip(p * dur - 0.4, 0, 1)
    phase = 2 * np.pi * np.cumsum(f0 * glide * vib) / SR
    att = np.clip(p * dur / 0.12, 0, 1)
    rel = np.clip((1.0 - p) * dur / 0.35, 0, 1)
    breath = att * rel
    out = np.zeros(n)
    for h in range(1, 22):
        bright = np.clip(breath * 1.4 - (h - 1) * 0.06, 0.0, 1.0)
        out += np.sin(h * phase) * bright / h ** 0.9
    out = apply_formants(out, [(480, 260, 1.0), (1150, 420, 0.6), (2400, 700, 0.25)])
    out += band(noise(n), 800, 4000) * breath * 0.02
    return reverb(out * breath, 1.6, 0.4, 3000)


SOUNDS = {
    "espada_choque": (sword_clash, 4),
    "escudo_bloqueio": (shield_block, 3),
    "golpe_corpo": (body_hit, 3),
    "golpe_vento": (swing, 3),
    "flecha": (arrow, 2),
    "casco": (hoof, 4),
    "grito_guerra": (war_cry, 2),
    "vitoria": (lambda v: war_cry(2), 1),
    "trompa": (horn, 2),
}


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.join(root, "godot", "assets", "audio", "sfx")
    os.makedirs(out_dir, exist_ok=True)
    for name, (fn, count) in SOUNDS.items():
        for v in range(count):
            path = os.path.join(out_dir, "%s_%d.wav" % (name, v + 1))
            peak = -4.0 if name in ("grito_guerra", "trompa") else -2.0
            write(path, fn(v), peak)
            print("ok", path)


if __name__ == "__main__":
    main()
