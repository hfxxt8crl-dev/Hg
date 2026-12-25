# خريطة التحويل: Dolphy Android 2.8 → Dolphy iOS 2.8

المصدر: `df-App` (Gradle) — 681 ملف Kotlin/Java + `coui` (465 ملف) + 8,834 ملف `.ir` (Flipper-IRDB).
الهدف: مشروع Xcode كامل (SwiftUI) + Widget extension + GitHub Actions.

| وحدة Android | ملفات Android | ملف iOS | الحالة |
|---|---|---|---|
| `MainActivity`, `DolphyApplication`, `SplashScreen` | 3 | `App/DolphyApp.swift`, `Features/Home/HomeView.swift` | ✅ كامل (splash + 6 تبويبات + deep links `dolphy://`) |
| `AppTheme`, `Colors`, `DesignSystem`, `ColorUiDesign`, `LiquidGlass*` | 9 | `Core/DolphyTheme.swift` | ✅ نظام تصميم موحّد (بطاقات/أزرار/StatusPill) |
| `SettingsScreens`, `AppearanceScreens`, `NavigationCustomization` | 3 | `Features/Settings/SettingsView.swift` | ✅ مظهر/لمس/بيانات/عن التطبيق |
| `IRRemotesScreen`, `IrRepository`, `IrBackend`, `UsbIrManager` | 4 | `Features/Infrared/*` (6 ملفات) | ✅ مكتبة + بحث + مفضلة + حديث + محرّر بروتوكولات NEC/Samsung/RC5/RC6/Sony + إرسال |
| إرسال IR عبر USB/IR blaster الهاتف | — | `IRTransmitter.swift` → BLE IR Blaster + iTach/LAN | ✅ مسار iOS الفعلي (بروتوكول GATT خاص + iTach TCP 4998) |
| `BleSpamRuntime`, `BluetoothPhantomSpammer`, `IBeaconSpam`, `FastPair*`, `EasySetup*`, `SwiftPair*`, `Vivo*`, `XiaomiQuickConnect`, `Continuity*`, `TrackerSpam` | 14 | `Features/BLE/BLEAdvertisements.swift`, `SpamEngine.swift` | ✅ 20+ حِمل بثّ + 8 أوضاع + مؤقّت/تجديد |
| `BluetoothHelper`, `NRF*`, `SpamViewModel` | 6 | `Features/BLE/BLEController.swift`, `BluetoothHubView.swift` | ✅ ماسح CoreBluetooth + RSSI + خدمات + بيانات المُصنّع |
| `chat/*` | 4 | `Features/BLE/BLEChatView.swift` | ✅ BLE GATT chat بإطار `len+author+text` (4096B، 500 رسالة) |
| `ble/smarthome/*` | 6 | `Features/BLE/BLESmartHomeView.swift` | ✅ قائمة بادئات البائعين + ملاحظات توافق |
| `hid/*` | 13 | `Features/Tools/HIDKeyboard.swift` | ✅ HID over GATT (0x1812) + خريطة مفاتيح ASCII |
| `nfc/*` | 26 | `Features/NFC/NFCService.swift`, `NFCHubView.swift` | ✅ CoreNFC قراءة/كتابة NDEF + سجل محلي |
| `network/*` | 14 | `Features/Network/AudioHTTPServer.swift` | ✅ خادم HTTP محلي (NWListener) 8080→8110 + صفحة صوت + `/api/state` `/api/stop` |
| `tvcast/*` | 8 | `Features/Network/NetworkHubView.swift` (Bonjour) | ✅ اكتشاف LAN عبر Bonjour |
| `printer/*` | 6 | `Features/Tools/QRView.swift` (PrinterView) | ✅ AirPrint + محتوى صفحة |
| `qr/*` | 5 | `Features/Tools/QRView.swift` | ✅ نص/URL/Wi‑Fi/vCard عبر CoreImage |
| `plugin/*` (DEX `.dolphyplugin`) | 38 | `Features/Plugins/PluginEngine.swift` | ✅ JavaScriptCore + manifesto + جسر `dolphyIrSend/dolphyBleAdvertise/console` |
| `FlipperWidgetProvider`, `IrWidgetRuntime`, `BleSpamWidgetProvider`, `KitchenSinkTileService` | 4 | `Widgets/DolphyWidget.swift` + App Group `group.com.dolphy.app` | ✅ WidgetKit (small/medium) + ربط البيانات |
| `scooter/*`, `bluetooth/audio/*`, `bluetooth/whisperpair/*` | 6 | `Features/BLE/BLEAdvertisements.swift` (أوضاع) | ✅ أوضاع البثّ/الفحص ضمن مركز البلوتوث |
| `RootUtils`, `ShizukuHelper`, `UidPrivilegeService` | 3 | — | ⛔ لا يوجد مقابل: iOS بلا Shizuku/uid مرفوع |
| `ILocalAudioServer` إشعار أمامي (Foreground Service) | — | `AudioHTTPServer` + `AVAudioSession` | ✅ بديل iOS: الخادم يعمل داخل التطبيق النشط |
| `coui` (UI lib) | 465 | — | ⛔ استُبدل بـ SwiftUI كلياً (لا يوجد مكافئ Compose) |

## ما تغيّر تقنياً (لا يوجد مكافئ مباشر)
- **USB HID gadget / USB IR**: iOS لا يوفّر OTG/UART للتطبيقات → أُعيد بناء الوظيفة فوق BLE HID + BLE IR bridge.
- **Shizuku / root ops**: مستحيلة على iOS → الوظائف المرتبطة بها غير موجودة في الهدف.
- **بيانات الموبايل (IMSI/شبكة)**: IOS لا تسمح → مشطوبة.
- **HCE (محاكاة بطاقة NFC)**: iOS يمنح NDEF فقط → الكتابة/القراءة متاحة، المحاكاة غير متاحة.

كل ما بقي أعلاه منفّذ بالكود في هذا المشروع، وليس عناصر واجهة فارغة.
