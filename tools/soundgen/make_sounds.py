"""สร้างไฟล์เสียงของเกมลง assets/audio
ใช้: python tools/soundgen/make_sounds.py [voice_raw.wav]
voice_raw.wav = เสียงพูดต้นฉบับ (mono 16-bit) จะถูกแต่งให้ทุ้มและก้องเป็นเสียง AI King"""
import sys, wave, pathlib
import numpy as np
SR = 44100
OUT = pathlib.Path(__file__).resolve().parents[2] / "assets" / "audio"

def save(name, x, peak=0.85):
    x = x / max(1e-9, np.abs(x).max()) * peak
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(name, round(len(x) / SR, 2), "s")

def bell(f, dur, decay):
    t = np.arange(int(SR * dur)) / SR
    s = sum(a * np.sin(2 * np.pi * f * m * t) * np.exp(-t * decay * d)
            for m, a, d in [(1, 1, 1), (2, .35, 1.6), (3, .15, 2.4), (4.2, .06, 4)])
    return s * np.minimum(1, t / .004)

def lowpass(x, fc):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(X / (1 + (f / fc) ** 4), len(x))

rng = np.random.default_rng(7)
# ตื้อ-ดึ่ง: สองโน้ต ต่ำแล้วสูง
x = np.zeros(int(SR * 1.9))
a, b = bell(523.25, 1.2, 4.0), bell(783.99, 1.5, 3.0)
x[:len(a)] += a; o = int(SR * .38); x[o:o + len(b)] += b
save("elevator_ding.wav", x)
# ลิฟต์กำลังเคลื่อนที่
t = np.arange(int(SR * 2.2)) / SR
hum = sum(np.sin(2 * np.pi * f * t + p) * g for f, p, g in [(55, 0, 1), (110, 1, .6), (165, 2, .3), (221, .5, .15)])
x = hum * (1 + .15 * np.sin(2 * np.pi * 5 * t)) + lowpass(rng.normal(size=len(t)), 300) * 2
save("elevator_move.wav", x * np.minimum(1, t / .3) * np.minimum(1, (2.2 - t) / .4), .5)
# ประตูลิฟต์เลื่อน
t = np.arange(int(SR * .9)) / SR
x = lowpass(rng.normal(size=len(t)), 1400) * np.sin(np.pi * t / .9) ** .7
k = np.exp(-np.maximum(0, t - .78) * 60) * (t > .78)
save("elevator_door.wav", x + k * np.sin(2 * np.pi * 90 * t) * 1.2, .5)

if len(sys.argv) > 1:
    with wave.open(sys.argv[1], "rb") as w:
        assert w.getnchannels() == 1 and w.getsampwidth() == 2
        r = w.getframerate(); v = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768
    on = np.where(np.abs(v) > .01)[0]; v = v[max(0, on[0] - 400):on[-1] + 800]
    # ทุ้มลงเล็กน้อย (0.92 เท่า) เน้นย่านพยัญชนะให้ฟังชัด แล้วใส่เสียงก้องเบา ๆ ตามหลัง
    # (ห้ามซ้อนเสียงถี่ ๆ หรือลดความเร็วมาก จะทำให้คำไทยอู้จนฟังไม่ออก)
    n = int(len(v) / r * SR / .92)
    X = np.fft.rfft(v); Y = np.zeros(n // 2 + 1, complex); m = min(len(X), len(Y)); Y[:m] = X[:m]
    f = np.fft.rfftfreq(n, 1 / SR)
    y = np.fft.irfft(Y * (1 + .8 / (1 + ((f - 2600) / 1300) ** 2)) * (f > 70), n)
    y /= np.abs(y).max()
    mix = np.zeros(n + int(SR * .9)); mix[:n] = y
    wet = lowpass(y, 2500)
    for d, g in [(.09, .10), (.17, .07), (.29, .045), (.43, .025)]:
        o = int(d * SR); mix[o:o + n] += wet * g
    save("king_voice.wav", mix, .95)
