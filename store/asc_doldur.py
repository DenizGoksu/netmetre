"""Mağaza sayfasını App Store Connect API ile doldurur (taslak; incelemeye GÖNDERMEZ).
   /usr/bin/python3 store/asc_doldur.py [--gorseller]
Metinler store/metin.json, görseller store/ekranlar/ (önce store/uret.py).
API anahtarı ve yardımcı ~/.appstoreconnect/asc.py'de (repoda değil)."""
import hashlib, json, os, sys, urllib.request
sys.path.insert(0, os.path.expanduser("~/.appstoreconnect"))
from asc import api

HERE = os.path.dirname(os.path.abspath(__file__))
APP = "6843988809"
T = json.load(open(os.path.join(HERE, "metin.json")))


def ok(label, res, good=(200, 201, 204)):
    st, body = res
    if st not in good:
        detail = body.get("errors", [{}])[0].get("detail") if isinstance(body, dict) else body
        print(f"HATA {label}: {st} {detail}"); return None
    print(f"tamam {label}"); return body


def one(path, **params):
    return api("GET", path, params=params or None)[1]["data"]


version = next(v for v in one(f"/v1/apps/{APP}/appStoreVersions") if v["attributes"]["appStoreState"] == "PREPARE_FOR_SUBMISSION")
vid = version["id"]
info = next(i for i in one(f"/v1/apps/{APP}/appInfos") if i["attributes"]["state"] != "READY_FOR_DISTRIBUTION")
iid = info["id"]

# Ad, alt başlık, gizlilik bağlantısı
loc = next(l for l in one(f"/v1/appInfos/{iid}/appInfoLocalizations") if l["attributes"]["locale"] == "tr")
ok("ad ve alt başlık", api("PATCH", f"/v1/appInfoLocalizations/{loc['id']}", body={"data": {"type": "appInfoLocalizations", "id": loc["id"],
   "attributes": {"name": T["name"], "subtitle": T["subtitle"], "privacyPolicyUrl": T["privacyPolicyUrl"]}}}))

# Açıklama, anahtar kelimeler, tanıtım metni, destek
vloc = next(l for l in one(f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations") if l["attributes"]["locale"] == "tr")
ok("açıklama", api("PATCH", f"/v1/appStoreVersionLocalizations/{vloc['id']}", body={"data": {"type": "appStoreVersionLocalizations", "id": vloc["id"],
   "attributes": {k: T[k] for k in ("description", "keywords", "promotionalText", "supportUrl")}}}))

# Telif, derleme (en yeni geçerli)
ok("telif", api("PATCH", f"/v1/appStoreVersions/{vid}", body={"data": {"type": "appStoreVersions", "id": vid, "attributes": {"copyright": T["copyright"]}}}))
builds = one("/v1/builds", **{"filter[app]": APP, "filter[processingState]": "VALID", "sort": "-uploadedDate", "limit": "1"})
ok(f"derleme {builds[0]['attributes']['version']}", api("PATCH", f"/v1/appStoreVersions/{vid}/relationships/build", body={"data": {"type": "builds", "id": builds[0]["id"]}}))

# Kategori: Eğitim, ikincil Verimlilik
ok("kategori", api("PATCH", f"/v1/appInfos/{iid}", body={"data": {"type": "appInfos", "id": iid, "relationships": {
   "primaryCategory": {"data": {"type": "appCategories", "id": "EDUCATION"}},
   "secondaryCategory": {"data": {"type": "appCategories", "id": "PRODUCTIVITY"}}}}}))

# Yaş sınırı: hiçbir içerik yok (4+). Alan türü bilinmiyorsa önce "NONE", olmazsa false denenir.
age = api("GET", f"/v1/appInfos/{iid}/ageRatingDeclaration")[1]["data"]
attrs = {}
for key, val in age["attributes"].items():
    if val is None and key not in ("kidsAgeBand", "gracRatingClassificationNumber", "developerAgeRatingInfoUrl"):
        attrs[key] = "NONE"
for _ in range(len(attrs) + 1):
    st, body = api("PATCH", f"/v1/ageRatingDeclarations/{age['id']}", body={"data": {"type": "ageRatingDeclarations", "id": age["id"], "attributes": attrs}})
    if st == 200: print("tamam yaş sınırı"); break
    errs = body.get("errors", []) if isinstance(body, dict) else []
    bad = [e.get("source", {}).get("pointer", "").rsplit("/", 1)[-1] for e in errs]
    bad = [b for b in bad if b in attrs and attrs[b] == "NONE"]
    if not bad: print("HATA yaş sınırı:", st, errs[:2]); break
    for b in bad: attrs[b] = False

# İçerik hakları: üçüncü taraf içerik yok
ok("içerik hakları", api("PATCH", f"/v1/apps/{APP}", body={"data": {"type": "apps", "id": APP, "attributes": {"contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"}}}))

# Fiyat: ücretsiz
free = next(p for p in one(f"/v1/apps/{APP}/appPricePoints", **{"filter[territory]": "TUR", "limit": "5"}) if p["attributes"]["customerPrice"] in ("0", "0.0"))
ok("ücretsiz", api("POST", "/v1/appPriceSchedules", body={"data": {"type": "appPriceSchedules", "relationships": {
    "app": {"data": {"type": "apps", "id": APP}},
    "baseTerritory": {"data": {"type": "territories", "id": "TUR"}},
    "manualPrices": {"data": [{"type": "appPrices", "id": "${fiyat}"}]}}},
   "included": [{"type": "appPrices", "id": "${fiyat}", "attributes": {"startDate": None},
                 "relationships": {"appPricePoint": {"data": {"type": "appPricePoints", "id": free["id"]}}}}]}))

# Satış bölgesi: yalnızca Türkiye. API her ülkenin listelenmesini ister (yoksa 409 verir ve
# uygulama onaydan sonra hiçbir ülkede satılmaz: "Removed from App Store"). Kayıt zaten varsa atlanır.
if api("GET", f"/v1/apps/{APP}/appAvailabilityV2")[0] == 200:
    print("tamam yalnızca Türkiye (zaten ayarlı)")
else:
    terr = [t["id"] for t in one("/v1/territories", limit="200")]
    ref = lambda i: f"${{t{i}}}"
    ok("yalnızca Türkiye", api("POST", "/v2/appAvailabilities", body={"data": {"type": "appAvailabilities", "attributes": {"availableInNewTerritories": False},
        "relationships": {"app": {"data": {"type": "apps", "id": APP}},
                          "territoryAvailabilities": {"data": [{"type": "territoryAvailabilities", "id": ref(i)} for i in range(len(terr))]}}},
       "included": [{"type": "territoryAvailabilities", "id": ref(i), "attributes": {"available": t == "TUR"},
                     "relationships": {"territory": {"data": {"type": "territories", "id": t}}}} for i, t in enumerate(terr)]}))

# Ekran görüntüleri (6,9 inç)
if "--gorseller" in sys.argv:
    sets = one(f"/v1/appStoreVersionLocalizations/{vloc['id']}/appScreenshotSets")
    s = next((x for x in sets if x["attributes"]["screenshotDisplayType"] == "APP_IPHONE_67"), None)
    if s:
        for old in one(f"/v1/appScreenshotSets/{s['id']}/appScreenshots"):
            api("DELETE", f"/v1/appScreenshots/{old['id']}")
    else:
        s = ok("görsel seti", api("POST", "/v1/appScreenshotSets", body={"data": {"type": "appScreenshotSets", "attributes": {"screenshotDisplayType": "APP_IPHONE_67"},
            "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": vloc["id"]}}}}}))["data"]
    folder = os.path.join(HERE, "ekranlar")
    for name in sorted(f for f in os.listdir(folder) if f.endswith(".png")):
        data = open(os.path.join(folder, name), "rb").read()
        shot = ok(f"görsel {name} kaydı", api("POST", "/v1/appScreenshots", body={"data": {"type": "appScreenshots", "attributes": {"fileName": name, "fileSize": len(data)},
            "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": s["id"]}}}}}))
        if not shot: continue
        for op in shot["data"]["attributes"]["uploadOperations"]:
            part = data[op["offset"]:op["offset"] + op["length"]]
            # Yükleme adresi imzalı; API anahtarı eklenirse reddediyor, o yüzden düz istek.
            req = urllib.request.Request(op["url"], data=part, method=op["method"],
                                         headers={h["name"]: h["value"] for h in op["requestHeaders"]})
            with urllib.request.urlopen(req, timeout=120) as r:
                if r.status >= 300: print("HATA parça yükleme", r.status)
        ok(f"görsel {name}", api("PATCH", f"/v1/appScreenshots/{shot['data']['id']}", body={"data": {"type": "appScreenshots", "id": shot["data"]["id"],
            "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}}))
