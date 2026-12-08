#!/bin/zsh
# Netmetre'yi arşivler ve App Store Connect'e (TestFlight) yükler.
#
#   tools/testflight.sh <derleme-no>            arşivler ve yükler
#   tools/testflight.sh <derleme-no> --arsiv    yüklemeden yalnızca arşivler (deneme için)
#
# TestFlight ve App Store derlemeleri her zaman iCloud'un canlı (Production) ortamını kullanır; model
# değişirse önce tools/cloudkit-schema.ckdb geliştirme ortamına yüklenip Console'dan canlıya aktarılmalı.
#
# Her yüklemede derleme numarası bir öncekinden büyük olmalı.
set -euo pipefail
cd "${0:A:h}/../ios"

BUILD=${1:?derleme numarası gerekli, ör. tools/testflight.sh 1}
shift
UPLOAD=1
for arg in "$@"; do
  case $arg in
    --arsiv) UPLOAD=0 ;;
    *) echo "bilinmeyen seçenek: $arg"; exit 2 ;;
  esac
done

xcodegen -q

ARCHIVE=build/Netmetre-$BUILD.xcarchive
rm -rf "$ARCHIVE"
xcodebuild -project Netmetre.xcodeproj -scheme Netmetre -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$ARCHIVE" -allowProvisioningUpdates \
  CURRENT_PROJECT_VERSION="$BUILD" archive -quiet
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
