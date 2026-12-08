"""App Store görselleri (6,9 inç, 1320x2868):  /usr/bin/python3 store/uret.py
Kaynak ekranlar store/kaynak/ (iPhone 17 Pro Max simülatörü, geliştirme derlemesi). Yeniden çekmek için:
  xcrun simctl status_bar booted override --time 9:41 --batteryState charged --batteryLevel 100
  xcrun simctl launch booted com.denizgoksu.netmetre -sinav yks -alan say -kurulumTamam YES \
    -hedefNet "<integer>85</integer>" -ornekVeri YES -bildirimSorma YES -sayacSifirla YES -sekme home
  (-sekme denemeler, -ekran "ders:Temel Matematik", -sekme calis -ekran odak|test; koyu için simctl ui booted appearance dark)
Yazı: SF Pro (sistem yazı tipi, dar ve kalın kesim); renkler ios/App/Theme.swift ile aynı."""
import os
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
SRC, OUT = os.path.join(HERE, "kaynak"), os.path.join(HERE, "ekranlar")
SF = "/System/Library/Fonts/SFNS.ttf"
W, H = 1320, 2868

LIGHT = dict(bg=(244, 245, 249), ink=(35, 37, 43), muted=(94, 98, 112), mark=(255, 224, 102), edge=(213, 216, 225))
DARK = dict(bg=(20, 21, 25), ink=(242, 243, 247), muted=(163, 167, 179), mark=(107, 90, 30), edge=(58, 61, 70))


def sf(size, weight, width=100):
    f = ImageFont.truetype(SF, size)
    f.set_variation_by_axes([width, min(96, size), 400, weight])
    return f


def wrap(draw, text, font, width):
    lines, cur = [], ""
    for w in text.split():
        t = (cur + " " + w).strip()
        if draw.textlength(t, font=font) <= width: cur = t
        else: lines.append(cur); cur = w
    return lines + [cur]


def rounded(img, r):
    m = Image.new("L", img.size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, img.width - 1, img.height - 1 + r], r, fill=255)
    out = Image.new("RGBA", img.size); out.paste(img, (0, 0), m); return out


def shot(src, title, marked, sub, name, theme=LIGHT):
    c = Image.new("RGB", (W, H), theme["bg"]); d = ImageDraw.Draw(c)
    big, x0, y = sf(132, 860, 72), 96, 210
    for line in wrap(d, title, big, W - 2 * x0):
        # Uygulamadaki geri sayım gibi: işaretli kelimelerin alt yarısında sarı şerit.
        x = x0
        for word in line.split():
            wl = d.textlength(word, font=big)
            if word.strip(".,?") in marked:
                d.rectangle([x - 10, y + 70, x + wl + 10, y + 142], fill=theme["mark"])
            x += d.textlength(word + " ", font=big)
        d.text((x0, y), line, font=big, fill=theme["ink"])
        y += 150
    small = sf(50, 500)
    y += 24
    for line in wrap(d, sub, small, W - 2 * x0):
        d.text((x0, y), line, font=small, fill=theme["muted"]); y += 68

    img = Image.open(os.path.join(SRC, src)).convert("RGB")
    w = 1080; h = int(img.height * w / img.width)
    img = img.resize((w, h), Image.LANCZOS)
    top = y + 90
    frame = Image.new("RGBA", (w + 8, h + 8))
    ImageDraw.Draw(frame).rounded_rectangle([0, 0, w + 7, h + 200], 96, fill=theme["edge"])
    c.paste(frame, ((W - w - 8) // 2, top - 4), frame)
    c.paste(rounded(img, 92), ((W - w) // 2, top), rounded(img, 92))
    c.save(os.path.join(OUT, f"{name}.png"))


shot("home.png", "Sınava kaç gün kaldı, netin nerede?", {"gün"},
     "YKS, KPSS, LGS, DGS, ALES ve YDS. Sınav tarihleri kendiliğinden güncellenir.", "1-geri-sayim")
shot("denemeler.png", "Her denemeden sonra ders ders net.", {"ders"},
     "Doğru ve yanlışı gir; net, sınavın kendi kuralıyla hesaplanır.", "2-denemeler")
shot("ders.png", "Hangi derste düştüğünü gör.", {"düştüğünü"},
     "Son net, ortalama, en iyi net ve başarı oranı tek ekranda.", "3-ders")
shot("odak.png", "Ders seç, pomodoroyu başlat.", {"pomodoroyu"},
     "Biten her tur o dersin bugünkü çalışmasına eklenir. Telefon kilitliyken de sayar.", "4-pomodoro")
shot("test.png", "Sınav temposunda soru çöz.", {"temposunda"},
     "Soru sayısını gir, süre önerilsin. Kaçıncı soruda olman gerektiğini gösterir.", "5-sureli")
shot("homedark.png", "Reklam yok, hesap yok.", {"yok"},
     "Verilerin telefonunda ve kendi iCloud'unda kalır. Biz hiçbir şey toplamıyoruz.", "6-reklamsiz", DARK)
