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
- [ ] Deneme ekleme, ders ders net grafikleri
- [ ] Pomodoro (odak ve mola süreleri ayarlanabilir)
- [ ] Süreli soru çözme: resmî sınav süresine göre soru başına süre önerisi
- [ ] Soru sayacı ve haftalık rapor
- [ ] Paylaşılabilir haftalık kart
- [ ] iCloud yedeği, widget'lar, kilit ekranı ve Dynamic Island sayacı

## Yapı

```
data/exams.json          Sınav tanımları: dersler, soru sayıları, net kuralı, tarih, tempo. Tek kaynak.
Sources/NetmetreCore     Arayüzden bağımsız çekirdek: sınav listesi, net hesabı, geri sayım, tempo. Swift paketi.
Tests/NetmetreCoreTests  Çekirdeğin testleri (Swift Testing).
ios/                     SwiftUI uygulaması. Xcode projesi project.yml'den üretilir.
tools/sync-data.sh       data/exams.json'ı paketin kaynaklarına kopyalar.
tools/make-icon.swift    Uygulama ikonunu (açık, koyu, tinted) çizer.
```

Yeni bir sınav eklemek ya da bir tarihi güncellemek için `data/exams.json` düzenlenir, ardından `tools/sync-data.sh` çalıştırılır. Testler iki dosyanın aynı olduğunu da denetler.

### Sınav tarihleri nasıl güncellenir

Sunucu yok. Uygulama, bu repodaki `data/exams.json` dosyasını en fazla altı saatte bir indirir ve `updated` alanı elindekinden yeniyse onu kullanır. ÖSYM ya da MEB yeni tarihi açıklayınca dosyada tarihi değiştirip `updated`'ı bugüne çekmek ve `main`'e göndermek yeter; uygulamayı yeniden yayınlamak gerekmez. Dosya güncellenmezse sayaç, sınavdan üç gün sonra 52 hafta sonrasındaki aynı güne "tahmini" olarak geçer. Kullanıcı tarihi Ayarlar'dan kendisi de değiştirebilir.

İndirme sırasında kullanıcıyla ilgili hiçbir bilgi gönderilmez.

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

## Lisans

[GPL-3.0](LICENSE)
