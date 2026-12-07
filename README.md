# Netmetre

YKS, KPSS, LGS, DGS, ALES ve YDS'ye hazırlananlar için deneme ve net takibi, geri sayım ve çalışma araçları. iOS uygulaması, Swift ve SwiftUI ile yazılıyor.

Hesap yok, sunucu yok, reklam yok. Bütün veriler telefonda ve kullanıcının kendi iCloud hesabında durur.

> Geliştirme aşamasında. App Store'da henüz yok.

## Neler var, neler geliyor

- [x] Sınav ve alan seçimi: ekranlar seçilen sınavın derslerine göre kurulur
- [x] Sınava kalan gün ve saat; tarihler uygulama güncellenmeden internetten yenilenir, sınav geçince gelecek yılın tahmini tarihine geçer
- [x] Açık ve koyu mod
- [x] Günlük çalışma ve hedef net
- [x] Net hesabı (YKS/KPSS/DGS/ALES'te 4 yanlış 1 doğruyu, LGS'de 3 yanlış 1 doğruyu götürür, YDS'de götürmez)
- [x] Deneme ekleme ve düzenleme, toplam ve ders ders net grafikleri, ana sayfada son net, önceki denemeye göre değişim ve en çok düşen ders
- [x] Pomodoro: odak ve mola süreleri ayarlanabilir, uygulama kapalıyken de doğru sayar, bitince bildirim gelir
- [x] Süreli soru çözme: resmî sınav süresine göre önerilen süre, anlık tempo ve sonuçta tempo karşılaştırması
- [x] Soru sayacı, haftalık ders ders süre ve soru özeti, çalışma serisi
- [ ] Paylaşılabilir haftalık kart
- [x] iCloud yedeği: denemeler, çalışmalar, sınav seçimi ve hedefler kullanıcının kendi iCloud'una (CloudKit özel veritabanı, iCloud anahtar-değer deposu)
- [ ] Widget'lar, kilit ekranı ve Dynamic Island sayacı

## Yapı

```
data/exams.json          Sınav tanımları: dersler, soru sayıları, net kuralı, tarih, tempo. Tek kaynak.
Sources/NetmetreCore     Arayüzden bağımsız çekirdek: sınav listesi, net hesabı, geri sayım, tempo. Swift paketi.
Tests/NetmetreCoreTests  Çekirdeğin testleri (Swift Testing).
ios/                     SwiftUI uygulaması. Xcode projesi project.yml'den üretilir.
tools/sync-data.sh       data/exams.json'ı paketin kaynaklarına kopyalar.
tools/make-icon.swift    Uygulama ikonunu (açık, koyu, tinted) çizer.
tools/update_dates.py    Sınav tarihlerini ÖSYM ve MEB takviminden okur (her gün GitHub Actions'ta çalışır).
```

Yeni bir sınav eklemek ya da bir tarihi güncellemek için `data/exams.json` düzenlenir, ardından `tools/sync-data.sh` çalıştırılır. Testler iki dosyanın aynı olduğunu da denetler.

### Sınav tarihleri nasıl güncellenir

Kimsenin elle güncellemesi gerekmez:

1. GitHub Actions her sabah `tools/update_dates.py`'yi çalıştırır. Betik [ÖSYM sınav takvimini](https://www.osym.gov.tr/Sayfa/SinavTakvimi) (YKS, KPSS, DGS, ALES, YDS) ve MEB'in yıllık sınav uygulama takvimini (LGS) okur. Her sınav için bir sonraki oturumu seçer; ALES ve YDS gibi yılda birkaç kez yapılan sınavlarda sayaç sıradaki oturuma kendiliğinden geçer. Tarih değiştiyse `data/exams.json`'ı günceller ve gönderir.
2. Uygulama bu dosyayı en fazla altı saatte bir indirir ve `updated` alanı elindekinden yeniyse onu kullanır. Uygulama güncellemesi gerekmez. İndirme sırasında kullanıcıyla ilgili hiçbir bilgi gönderilmez.
3. Takvim henüz açıklanmadıysa uygulama, sınavdan üç gün sonra 52 hafta sonraki aynı güne "tahmini" olarak geçer. Kullanıcı tarihi Ayarlar'dan kendisi de değiştirebilir.

Okunan tarih hafta içine denk geliyorsa ya da bir kaynak okunamıyorsa dosyaya yazılmaz, görev başarısız olur ve GitHub e-posta atar.

## Çalıştırma

Gerekenler: Xcode 26 veya üstü, [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
swift test                 # çekirdek testleri
cd ios && xcodegen         # Netmetre.xcodeproj üretir
open Netmetre.xcodeproj
```

Gerçek cihazda denemek için Xcode'da Signing & Capabilities altından kendi takımını seç.

## İletişim

Murat Deniz Demir · muratdenizdemir.dev@gmail.com

Destek sayfası: https://denizgoksu.github.io/netmetre/ · [Gizlilik politikası](https://denizgoksu.github.io/netmetre/gizlilik)

## Lisans

[GPL-3.0](LICENSE)
