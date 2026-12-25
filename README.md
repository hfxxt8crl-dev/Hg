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
