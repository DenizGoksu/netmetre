#!/usr/bin/env python3
"""Sınav tarihlerini resmî takvimlerden okuyup data/exams.json'ı günceller.

- ÖSYM (YKS, KPSS, DGS, ALES, YDS): https://www.osym.gov.tr/Sayfa/SinavTakvimi
- MEB (LGS): ODSGM ana sayfasındaki "YYYY Yılı Sınav Uygulama Takvimi" PDF'i (pdftotext -layout gerekir)

Her sınav için bugünden sonraki ilk oturum seçilir; ALES ve YDS gibi yılda birkaç kez yapılan
sınavlarda sayaç bir sonraki oturuma kendiliğinden geçer. GitHub Actions her gün çalıştırır
(.github/workflows/update-dates.yml). Bir kaynak okunamazsa çıkış kodu 1 olur ve GitHub e-posta atar;
okunabilen kaynaklardaki değişiklikler yine de yazılır.

Yalnızca standart kütüphane kullanır.  Kullanım:  python3 tools/update_dates.py [--only osym|meb]
"""
from __future__ import annotations

import argparse
import datetime as dt
import html
import json
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data" / "exams.json"
COPY = ROOT / "Sources" / "NetmetreCore" / "Resources" / "exams.json"
TZ = dt.timezone(dt.timedelta(hours=3))  # Türkiye
USER_AGENT = "NetmetreTarihGuncelleyici/1.0 (+https://github.com/DenizGoksu/netmetre)"
GRACE_DAYS = 3  # uygulamadaki Exam.gracePeriod ile aynı: sınav günlerinde tarih değişmez

OSYM_URL = "https://www.osym.gov.tr/Sayfa/SinavTakvimi"
ODSGM_URL = "https://odsgm.meb.gov.tr/"

# ÖSYM takvimindeki satırı uygulamadaki sınava eşleyen kurallar: (kod, oturum adı deseni).
OSYM_RULES = {
    "yks": ("YKS", re.compile(r"^\d{4}-YKS 1\. Oturum \(TYT\)$")),
    # Adı yıldan yıla değişebiliyor ("KPSS Lisans", "KPSS A Grubu"); Genel Yetenek-Genel Kültür oturumu alınır.
    "kpss": ("KPSS", re.compile(r"^\d{4}-KPSS (?!Ön Lisans|Ortaöğretim).*\(Genel Yetenek-Genel Kültür\)$")),
    "dgs": ("DGS", re.compile(r"^\d{4}-DGS$")),
    "ales": ("ALES", re.compile(r"^\d{4}-ALES/\d+$")),
    "yds": ("YDS", re.compile(r"^\d{4}-YDS/\d+$")),
}
DEFAULT_TIME = {"yks": "10:15", "kpss": "10:15", "dgs": "10:15", "ales": "10:15", "yds": "10:15", "lgs": "09:30"}
MONTHS = {"Ocak": 1, "Şubat": 2, "Mart": 3, "Nisan": 4, "Mayıs": 5, "Haziran": 6,
          "Temmuz": 7, "Ağustos": 8, "Eylül": 9, "Ekim": 10, "Kasım": 11, "Aralık": 12}


class SourceError(Exception):
    pass


def fetch(url: str) -> bytes:
    last = None
    for attempt in range(3):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(req, timeout=30) as r:
                return r.read()
        except Exception as e:  # ağ hatası: kısa bekleyip yeniden dene
            last = e
            time.sleep(5 * (attempt + 1))
    raise SourceError(f"{url} indirilemedi: {last}")


def flatten(page: str) -> str:
    """HTML'i etiketlerin yerine | koyarak tek satır metne çevirir."""
    page = re.sub(r"<script.*?</script>|<style.*?</style>", "", page, flags=re.S)
    text = re.sub(r"<[^>]+>", "|", html.unescape(page))
    text = re.sub(r"\s+", " ", text)
    return re.sub(r"(\|\s*)+", "|", text)


def parse_osym(text: str) -> dict[str, list[dt.datetime]]:
    """Düzleştirilmiş takvim metninden sınav kimliği → oturum başlangıçları."""
    rows = re.findall(r"\|(YKS|KPSS|ALES|DGS|YDS) \|[^|]+\|([^|]+)\|Sınav Tarihi:\|(\d\d)\.(\d\d)\.(\d{4})(?: (\d\d:\d\d))?", text)
    if not rows:
        raise SourceError("ÖSYM takviminde hiç sınav satırı bulunamadı; sayfa yapısı değişmiş olabilir.")
    found: dict[str, set[dt.datetime]] = {}
    for code, session, day, month, year, clock in rows:
        for exam_id, (rule_code, pattern) in OSYM_RULES.items():
            if code == rule_code and pattern.match(session.strip()):
                hh, mm = (clock or DEFAULT_TIME[exam_id]).split(":")
                found.setdefault(exam_id, set()).add(dt.datetime(int(year), int(month), int(day), int(hh), int(mm), tzinfo=TZ))
    return {k: sorted(v) for k, v in found.items()}


def parse_meb_pdf_text(text: str) -> list[dt.datetime]:
    """MEB sınav uygulama takviminin `pdftotext -layout` çıktısından LGS (Merkezî Sınav) tarihleri.

    -layout tablo satırlarını korur ve satırlar boş satırla ayrılır. Tarih yalnızca Merkezî Sınav'ın
    kendi bloğundan alınır; blokta tek bir tarih yoksa okuma güvenilmez sayılır.
    """
    out = []
    for block in re.split(r"\n\s*\n", text):
        if not re.search(r"Merkez[îi] Sınav", block):
            continue
        dates = re.findall(r"(\d{1,2}) (%s) (\d{4})" % "|".join(MONTHS), block)
        if len(dates) != 1:
            raise SourceError(f"MEB takviminde Merkezî Sınav satırında {len(dates)} tarih var, okuma güvenilmez.")
        day, month, year = dates[0]
        hh, mm = DEFAULT_TIME["lgs"].split(":")
        out.append(dt.datetime(int(year), MONTHS[month], int(day), int(hh), int(mm), tzinfo=TZ))
    return sorted(set(out))


def fetch_meb() -> dict[str, list[dt.datetime]]:
    page = fetch(ODSGM_URL).decode("utf-8", "ignore")
    links = re.findall(r'href="([^"]+\.pdf)"[^>]*title="(\d{4}) Yılı Sınav Uygulama Takvimi"', page)
    if not links:
        raise SourceError("ODSGM ana sayfasında sınav uygulama takvimi bağlantısı bulunamadı.")
    if not shutil.which("pdftotext"):
        raise SourceError("pdftotext yok (poppler-utils kurulmalı).")
    dates: list[dt.datetime] = []
    for href, _year in links:
        url = href if href.startswith("http") else ODSGM_URL.rstrip("/") + "/" + href.lstrip("/")
        url = urllib.request.quote(url, safe=":/%")
        with tempfile.TemporaryDirectory() as tmp:
            pdf = Path(tmp) / "takvim.pdf"
            pdf.write_bytes(fetch(url))
            text = subprocess.run(["pdftotext", "-layout", str(pdf), "-"], capture_output=True, text=True, check=True).stdout
        dates += parse_meb_pdf_text(text)
    if not dates:
        raise SourceError("MEB takviminde Merkezî Sınav (LGS) satırı bulunamadı; PDF yapısı değişmiş olabilir.")
    return {"lgs": sorted(set(dates))}


def upcoming(dates: list[dt.datetime], today: dt.date) -> dt.datetime | None:
    """Bugünden sonraki ilk oturum; sınav günlerinde (GRACE_DAYS) o oturum kalır."""
    for d in dates:
        if d.date() + dt.timedelta(days=GRACE_DAYS) > today:
            return d
    return None


def check(exam_id: str, d: dt.datetime, today: dt.date) -> None:
    """Okunan tarih makul değilse yazma: hafta sonu olmalı ve en fazla iki yıl ileride."""
    if d.weekday() < 5:
        raise SourceError(f"{exam_id}: {d:%d.%m.%Y} hafta içine denk geliyor, okuma hatası olabilir.")
    if not (today - dt.timedelta(days=GRACE_DAYS) <= d.date() <= today + dt.timedelta(days=800)):
        raise SourceError(f"{exam_id}: {d:%d.%m.%Y} beklenen aralığın dışında.")


def apply(doc: str, exam_id: str, new: dt.datetime) -> tuple[str, str | None]:
    """exams.json metninde bir sınavın tarihini değiştirir; biçimlendirme korunur. (yeni metin, eski tarih)"""
    pattern = re.compile(r'("id": "%s",.*?"date": ")([^"]+)(",\s*"dateConfirmed": )(true|false)' % re.escape(exam_id), re.S)
    m = pattern.search(doc)
    if not m:
        raise SourceError(f"{exam_id} exams.json'da bulunamadı.")
    old = m.group(2)
    old_dt = dt.datetime.fromisoformat(old)
    if old_dt.date() == new.date():
        new = new.replace(hour=old_dt.hour, minute=old_dt.minute)  # saat elle düzeltildiyse koru
    value = new.isoformat()
    if value == old and m.group(4) == "true":
        return doc, None
    return doc[:m.start()] + m.group(1) + value + m.group(3) + "true" + doc[m.end():], old


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", choices=["osym", "meb"])
    args = parser.parse_args()

    today = dt.datetime.now(TZ).date()
    doc = DATA.read_text(encoding="utf-8")
    errors: list[str] = []
    changes: list[str] = []

    sources = []
    if args.only in (None, "osym"):
        sources.append(("ÖSYM", lambda: parse_osym(flatten(fetch(OSYM_URL).decode("utf-8", "ignore")))))
    if args.only in (None, "meb"):
        sources.append(("MEB", fetch_meb))

    for name, load in sources:
        try:
            found = load()
        except (SourceError, subprocess.CalledProcessError) as e:
            errors.append(f"{name}: {e}")
            continue
        for exam_id, dates in found.items():
            print(f"{name} {exam_id}: " + ", ".join(f"{d:%d.%m.%Y}" for d in dates))
            nxt = upcoming(dates, today)
            if nxt is None:
                print(f"{exam_id}: {name} takviminde yaklaşan oturum yok, eldeki tarih kalıyor.")
                continue
            try:
                check(exam_id, nxt, today)
                doc, old = apply(doc, exam_id, nxt)
            except SourceError as e:
                errors.append(str(e))
                continue
            if old is not None:
                new_value = dt.datetime.fromisoformat(old).isoformat() if dt.datetime.fromisoformat(old).date() == nxt.date() else nxt.isoformat()
                changes.append(f"{exam_id}: {old} kesinleşti" if new_value == old else f"{exam_id}: {old} → {new_value}")

    if changes:
        doc = re.sub(r'"updated": "[^"]+"', '"updated": "%s"' % dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), doc, count=1)
        json.loads(doc)  # bozuk dosya asla yazılmaz
        DATA.write_text(doc, encoding="utf-8")
        shutil.copyfile(DATA, COPY)
        print("Güncellendi:\n  " + "\n  ".join(changes))
    else:
        print("Tarihlerde değişiklik yok.")

    if errors:
        print("Hatalar:\n  " + "\n  ".join(errors), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
