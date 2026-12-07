"""tools/update_dates.py testleri.  Çalıştırma:  python3 -m unittest discover -s tools"""
import datetime as dt
import json
import unittest
from pathlib import Path

import update_dates as u

# ÖSYM takvim sayfasının düzleştirilmiş hâlinden kesit (Aralık 2026).
OSYM = (
    "|YKS |Yükseköğretim Kurumları Sınavı |2027-YKS 1. Oturum (TYT) |Sınav Tarihi:|19.06.2027|"
    "|YKS |Yükseköğretim Kurumları Sınavı |2027-YKS 2. Oturum (AYT) |Sınav Tarihi:|20.06.2027|"
    "|YKS |Yükseköğretim Kurumları Sınavı |2027-YKS 1. Oturum (TYT) |Başvuru Tarihi:|05.02.2027|01.03.2027|"
    "|KPSS |Kamu Personel Seçme Sınavı |2026-KPSS Lisans (Genel Yetenek-Genel Kültür) |Sınav Tarihi:|06.09.2026|"
    "|KPSS |Kamu Personel Seçme Sınavı |2027-KPSS A Grubu (Genel Yetenek-Genel Kültür) |Sınav Tarihi:|12.09.2027|"
    "|KPSS |Kamu Personel Seçme Sınavı |2027-KPSS A Grubu (Alan Bilgisi) 1. gün |Sınav Tarihi:|18.09.2027|"
    "|KPSS |Kamu Personel Seçme Sınavı |2026-KPSS Ön Lisans |Sınav Tarihi:|04.10.2026 10:15|"
    "|DGS |Dikey Geçiş Sınavı |2027-DGS |Sınav Tarihi:|18.07.2027|"
    "|ALES |Akademik Personel ve Lisansüstü Eğitimi Giriş Sınavı |2026-ALES/3 |Sınav Tarihi:|29.11.2026 10:15|"
    "|ALES |Akademik Personel ve Lisansüstü Eğitimi Giriş Sınavı |2027-ALES/1 |Sınav Tarihi:|18.04.2027|"
    "|ALES |Akademik Personel ve Lisansüstü Eğitimi Giriş Sınavı |2027-ALES/2 |Sınav Tarihi:|11.07.2027|"
    "|e-YDS |Elektronik Yabancı Dil Sınavı |e-YDS 2027/1 İngilizce |Sınav Tarihi:|16.01.2027|"
    "|YDS |Yabancı Dil Bilgisi Seviye Tespit Sınavı |2027-YDS/1 |Sınav Tarihi:|28.03.2027|"
)

# MEB 2026 Sınav Uygulama Takvimi PDF'inin `pdftotext -layout` çıktısından kesit (GitHub sunucusunda alındı).
MEB = """     2025-2026 Eğitim-Öğretim Yılı II.                       7. Sınıf Matematik 2 Haziran 2026
     Dönem Ülke Geneli Ortak II. Yazılı
16   Sınavlar 2026/3                         Yazılı Sınav    9. Sınıf Türk Dili
                                                             ve Edebiyatı         3 Haziran 2026

     Sınavla Öğrenci Alacak Ortaöğretim
17   Kurumlarına İlişkin Merkezî Sınav        Yazılı Sınav                        13 Haziran 2026
     (8. Sınıflar) 2026/MS

                                               e-Sınav                            Temmuz 2026
     Açık Öğretim Kurumları III. Dönem
18   Sınavı 2025-2026 AÖO-AÖL-AÖİHL-
     MAÖL/3                                  Yazılı Sınav                         18-19 Temmuz 2026
"""

# Düzen bozulup komşu satırların tarihleri aynı bloğa karışırsa okuma reddedilir.
MEB_MIXED = """17   Kurumlarına İlişkin Merkezî Sınav   13 Nisan-22 Mayıs 2026
     (8. Sınıflar) 2026/MS               13 Haziran 2026
"""

TODAY = dt.date(2026, 12, 7)


class ParseTests(unittest.TestCase):
    def test_osym_rows(self):
        found = u.parse_osym(OSYM)
        self.assertEqual([d.date() for d in found["yks"]], [dt.date(2027, 6, 19)], "başvuru satırı ve AYT alınmaz")
        self.assertEqual(found["yks"][0].strftime("%H:%M"), "10:15")
        self.assertEqual([d.date() for d in found["kpss"]], [dt.date(2026, 9, 6), dt.date(2027, 9, 12)], "Ön Lisans ve Alan Bilgisi alınmaz")
        self.assertEqual([d.date() for d in found["yds"]], [dt.date(2027, 3, 28)], "e-YDS alınmaz")
        self.assertEqual(len(found["ales"]), 3)

    def test_osym_layout_change_fails(self):
        with self.assertRaises(u.SourceError):
            u.parse_osym("|Başka bir sayfa|")

    def test_meb(self):
        self.assertEqual(u.parse_meb_pdf_text(MEB), [dt.datetime(2026, 6, 13, 9, 30, tzinfo=u.TZ)])

    def test_meb_ambiguous_fails(self):
        with self.assertRaises(u.SourceError):
            u.parse_meb_pdf_text(MEB_MIXED)

    def test_upcoming_picks_next_session(self):
        ales = u.parse_osym(OSYM)["ales"]
        self.assertEqual(u.upcoming(ales, TODAY).date(), dt.date(2027, 4, 18), "geçmiş ALES/3 atlanır")
        self.assertEqual(u.upcoming(ales, dt.date(2027, 4, 20)).date(), dt.date(2027, 4, 18), "sınav günlerinde kalır")
        self.assertEqual(u.upcoming(ales, dt.date(2027, 4, 21)).date(), dt.date(2027, 7, 11), "sonra bir sonraki oturum")
        self.assertIsNone(u.upcoming(ales, dt.date(2027, 8, 1)))

    def test_sanity_check(self):
        u.check("yks", dt.datetime(2027, 6, 19, 10, 15, tzinfo=u.TZ), TODAY)  # cumartesi
        with self.assertRaises(u.SourceError):
            u.check("yks", dt.datetime(2027, 6, 17, 10, 15, tzinfo=u.TZ), TODAY)  # perşembe
        with self.assertRaises(u.SourceError):
            u.check("yks", dt.datetime(2030, 6, 15, 10, 15, tzinfo=u.TZ), TODAY)  # çok ileride


class ApplyTests(unittest.TestCase):
    doc = (Path(__file__).resolve().parent.parent / "data" / "exams.json").read_text(encoding="utf-8")

    def test_changes_only_target_exam(self):
        new = dt.datetime(2027, 9, 19, 10, 15, tzinfo=u.TZ)
        out, old = u.apply(self.doc, "kpss", new)
        self.assertIsNotNone(old)
        data = {e["id"]: e for e in json.loads(out)["exams"]}
        self.assertEqual(data["kpss"]["date"], "2027-09-19T10:15:00+03:00")
        self.assertTrue(data["kpss"]["dateConfirmed"])
        before = {e["id"]: e for e in json.loads(self.doc)["exams"]}
        self.assertEqual(data["yks"], before["yks"])
        self.assertEqual(len(out.splitlines()), len(self.doc.splitlines()), "biçim korunur")

    def test_same_date_keeps_time_and_reports_no_change(self):
        current = dt.datetime.fromisoformat(json.loads(self.doc)["exams"][0]["date"])
        out, old = u.apply(self.doc, "yks", current.replace(hour=9, minute=0))
        if json.loads(self.doc)["exams"][0]["dateConfirmed"]:
            self.assertIsNone(old)
            self.assertEqual(out, self.doc)


if __name__ == "__main__":
    unittest.main()
