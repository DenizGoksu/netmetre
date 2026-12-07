#!/bin/zsh
# Netmetre'yi arşivler ve App Store Connect'e (TestFlight) yükler.
#
#   tools/testflight.sh <derleme-no>            normal derleme: iCloud canlı (Production) ortamı
#   tools/testflight.sh <derleme-no> --sema     şema derlemesi: iCloud geliştirme ortamına bağlanır ve açılışta
#                                               veri yapısını oraya yükler. Sonra CloudKit Console'da
#                                               Schema > Deploy Schema Changes ile canlıya aktarılır.
#   ... --arsiv                                 yüklemeden yalnızca arşivler (deneme için)
#
# Her yüklemede derleme numarası bir öncekinden büyük olmalı.
set -euo pipefail
cd "${0:A:h}/../ios"

BUILD=${1:?derleme numarası gerekli, ör. tools/testflight.sh 1}
shift
SEMA=0; UPLOAD=1
for arg in "$@"; do
  case $arg in
    --sema) SEMA=1 ;;
    --arsiv) UPLOAD=0 ;;
    *) echo "bilinmeyen seçenek: $arg"; exit 2 ;;
  esac
done

xcodegen -q
extra=()
if (( SEMA )); then
  extra=(CODE_SIGN_ENTITLEMENTS=App/Netmetre-Sema.entitlements SWIFT_ACTIVE_COMPILATION_CONDITIONS=CLOUDKIT_SCHEMA)
fi

ARCHIVE=build/Netmetre-$BUILD.xcarchive
rm -rf "$ARCHIVE"
xcodebuild -project Netmetre.xcodeproj -scheme Netmetre -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$ARCHIVE" -allowProvisioningUpdates \
  CURRENT_PROJECT_VERSION="$BUILD" "${extra[@]}" archive -quiet
echo "Arşiv: $ARCHIVE"
(( UPLOAD )) || exit 0

cat > build/ExportOptions.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>signingStyle</key><string>automatic</string>
  <key>teamID</key><string>J2Y83JDQS3</string>
</dict></plist>
PLIST
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportOptionsPlist build/ExportOptions.plist \
  -exportPath build/export -allowProvisioningUpdates
echo "Yüklendi: derleme $BUILD. App Store Connect'te işlenmesi birkaç dakika sürer."
