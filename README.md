# Dolphy iOS 2.8 — تحويل كامل من مشروع Android

تطبيق iOS (SwiftUI) مبني من مشروع `df-App` الأندرويدي: نفس الشاشات والوظائف (IR، BLE spam، NFC، شبكة/صفحة صوت، QR، HID، Plugins، Widgets) مع مسارات iOS الأصلية.

## ما داخل المشروع
```
Dolphy/
  App/DolphyApp.swift            # @main + Splash + deep links
  Core/{AppState,DolphyTheme}    # حالة التطبيق، تخزين، نظام تصميم
  Features/Infrared/             # 6 ملفات: نماذج، محلّل .ir، مُرمّز بروتوكولات، مكتبة، إرسال، واجهات
  Features/BLE/                  # 5 ملفات: CoreBluetooth، حِمل بثّ، محرّك spam، واجهات، chat
  Features/NFC/                  # CoreNFC قراءة/كتابة NDEF
  Features/Network/              # خادم HTTP محلي + Bonjour
  Features/Tools/                # QR، HID، طباعة
  Features/Plugins/              # JavaScriptCore plugin host
  Resources/IRDB/                # 8,803 ملف .ir (Flipper-IRDB كامل)
  Resources/Plugins/             # مثالَي plugin
Widgets/DolphyWidget.swift       # WidgetKit
.github/workflows/ios.yml        # بناء تلقائي على GitHub (macOS runner)
Scripts/{import_irdb.sh,make_repo.sh}
project.yml                      # XcodeGen
```

## البناء عبر GitHub (المطلوب)
يجهّز الـ workflow إطار CPython وحزم Python المتوافقة تلقائياً قبل توليد مشروع Xcode.
للبناء المحلي على macOS نفّذ أولاً `bash Scripts/prepare_python_ios.sh`، ثم ثبّت
المتطلبات الموجودة في `Dolphy/Resources/Python/requirements-ios.txt` وشغّل
أوامر XcodeGen/Xcode أدناه. لا يمكن بناء هدف iOS من Windows أو Linux.

```bash
git init && git add -A && git commit -m "Dolphy iOS 2.8"
gh repo create dolphy-ios --private --source=. --remote=origin --push
# أو: sh Scripts/make_repo.sh dolphy-ios
```
ثم في GitHub → **Actions → iOS Build**:
1. `xcodegen generate`
2. `xcodebuild -sdk iphoneos -configuration Release CODE_SIGNING_ALLOWED=NO`
3. يحزم `Payload/Dolphy.app` → `Dolphy-unsigned.ipa`
4. يرفعه كـartifact، ومع وسم `v2.8.0` يرفقه كـRelease.

للتوقيع على جهازك: افتح المشروع في Xcode → Signing & Capabilities → Team، أو مرّر `DEVELOPMENT_TEAM` في الـworkflow.

## البناء محلياً (macOS)
```bash
brew install xcodegen
xcodegen generate
xcodebuild -project Dolphy.xcodeproj -scheme Dolphy -sdk iphoneos -configuration Release build
```

## التشغيل الأول
- IR: اختر فئة → ماركة → موديل → زر، الإرسال يمرّ عبر `IR output` (BLE IR Blaster أو iTach LAN).
- BLE: `Scanner` للفحص، `Spam lab` للبثّ، `Dolphy Chat` للمحادثة القريبة.
- NFC: قراءة/كتابة NDEF (يتطلب جهاز بكامل NFC وEntitlement).
- Network: شغّل الخادم → QR → افتح الصفحة من جهاز آخر.


## Python Runtime (iOS)

Dolphy embeds CPython 3.13.18 using the BeeWare Python-Apple-support XCFramework.
The pinned framework is downloaded during the macOS GitHub Actions build by
`Scripts/prepare_python_ios.sh`; the workflow also bundles a curated set of
pure-Python packages. Python plugins are loaded from `Documents/PythonPlugins`.
The Scripts screen retains JavaScript plugins and adds a Python Plugins panel.

Package providers are separated by capability: bundled packages work offline;
PyPI is metadata-only; native iOS wheels must be built and packaged for iOS.
Desktop/Linux wheels and arbitrary runtime `pip install` are not supported.
See `Dolphy/Resources/Python/README.md` for details.

The supplied Dolphy logo is installed as the iOS App Icon in the asset catalog.
