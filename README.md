<p align="center">
  <img src="assets/images/brand_banner.png" alt="ArsinFreeNet Brand Banner" width="100%" />
</p>

# 🛡️ ArsinFreeNet

**نرم‌افزار رایگان، متن‌باز و دو‌زبانه (فارسی / انگلیسی) برای اتصال آزاد به اینترنت — برای ویندوز، گوشی اندروید و تلویزیون اندروید (Android TV)**

**Free, open-source, bilingual (Persian / English) universal VPN client for Windows, Android Phones, and Android TV.**

---

## ✨ ویژگی‌ها (Features)

- 🌐 **کاملاً دو‌زبانه (فارسی راست‌به‌چپ + انگلیسی چپ‌به‌راست)** با فونت رسمی فارسی **وزیرمتن (Vazirmatn)** و دکمه تغییر سریع زبان.
- 💻📱📺 **یکپارچه برای سه پلتفرم**:
  - **ویندوز (Windows x64)**: هسته رسمی `sing-box` همراه با حالت System Proxy (بدون نیاز به دسترسی ادمین) و حالت VPN کامل (TUN).
  - **گوشی اندروید (Android)**: سرویس بومی `VpnService` + `sing-box` + `hev-socks5-tunnel`.
  - **تلویزیون اندروید (Android TV)**: پشتیبانی کامل از کنترل (D-Pad Focus Highlight)، بنر رسمی لانچر تلویزیون (`LEANBACK_LAUNCHER`) و پشتیبانی از پردازنده‌های `arm64-v8a` و `armeabi-v7a`.
- 📡 **اشتراک‌های رایگان زنده به تفکیک اپراتور (`mahsanet/MahsaFreeConfig`)**:
  - دسته‌بندی مستقیم به دو بخش **همراه اول (MCI)** و **ایرانسل (MTN)** هنگام زدن دکمه **«افزودن ساب / Add Subscription»**.
  - نمایش تاریخ و ساعت آخرین بروزرسانی کنار هر اشتراک و انتخاب تکی یا گروهی.
- 🗂️ **صفحه اختصاصی کانفیگ‌ها + تست سرعت دانلود و آپلود واقعی**:
  - کلیک روی هر اشتراک شما را مستقیم به صفحه کانفیگ‌های همان ساب هدایت می‌کند.
  - فیلتر پروتکل، **تست پینگ دقیق واقعی با `sing-box`**، **تست سرعت دانلود و آپلود (Mbps)** با انتخاب محدوده (همه / پینگ خوب / همه پینگ‌داده‌ها)، **یافتن بهترین کانفیگ سالم** و **اتصال به سریع‌ترین سرور**.
- ⚡ **پشتیبانی از انواع پروتکل‌های VPN** (با قدرت هسته `sing-box`):
  - `VLESS` (Reality / TLS / WS / gRPC / HTTPUpgrade / Vision)
  - `VMess`, `Trojan`, `Shadowsocks`, `Hysteria2`, `Hysteria`, `TUIC`, `WireGuard`, `SOCKS5`, `HTTP`, `SSH`
- 📊 **مانیتورینگ لحظه‌ای و کل مصرف ترافیک**:
  - نمایش سرعت **دانلود لحظه‌ای**، **آپلود لحظه‌ای**، نمودار زنده و **حجم کل دانلود و آپلود**.
- ⚙️ **تنظیمات حرفه‌ای و ظاهر سبک الهام‌گرفته از Hiddify**:
  - پیش‌تنظیم منطقه **ایران** (عبور مستقیم دامنه‌های `.ir` و شبکه محلی)، تنظیمات **DNS**، **ترفندهای TLS (TLS Fragment)** برای عبور از فیلترینگ شدید، تم تاریک/AMOLED/روشن، بکاپ JSON و صفحه گزارش زنده (Logs).
- 🔄 **معماری ماژولار و قابلیت ارتقا (Auto-Update Ready)**:
  - بررسی خودکار نسخه‌های جدید از GitHub Releases (`ArsinShaabani/ArsinFreeNet`) و دانلود تک‌کلیکی نسخه جدید.

---

## 🏗️ معماری پروژه (Architecture)

```text
ArsinFreeNet
├── lib/
│   ├── core/          # Constants, Material 3 Theme (Dark/AMOLED/Light), Formatters
│   ├── l10n/          # Complete Bilingual Persian (RTL) & English (LTR) strings
│   ├── models/        # VpnConfig, SubscriptionItem, AppSettings, TrafficStats
│   ├── services/
│   │   ├── catalog/   # Live GitHub MahsaFreeConfig (MCI & MTN) catalog & safe streamer
│   │   ├── parser/    # Universal multi-protocol URI & Base64 subscription parser
│   │   ├── singbox/   # sing-box 1.14 JSON config generator & strict pre-validator
│   │   ├── ping/      # Accurate chunked URL-test ping & real Download/Upload speed tester
│   │   ├── desktop/   # Windows System Tray & minimize-to-tray controller
│   │   ├── vpn/       # Cross-platform Windows & Android sing-box engine controller
│   │   ├── storage/   # Local persistence & JSON backup exporter
│   │   └── updater/   # GitHub Releases self-update checker
│   ├── providers/     # Reactive AppController state management
│   └── presentation/  # Home, Subscriptions, Configs, Settings, Logs, TV Focus Cards
├── android/           # Native Kotlin VpnService + hev-socks5-tunnel JNI + Android TV Leanback
└── .github/workflows/ # Automated CI tests + Multi-platform Windows & Android APK Releases
```

---

## 📥 دانلود و نصب (Download & Install)

از بخش **[Releases](https://github.com/ArsinShaabani/ArsinFreeNet/releases)** نسخه مناسب دستگاه خود را دانلود کنید:

- **Windows (x64)**: فایل `ArsinFreeNet-windows-x64.zip` را اکسترکت و `arsin_freenet.exe` را اجرا کنید.
- **Android Phone**: فایل `ArsinFreeNet-android-arm64-v8a.apk` یا نسخه همگانی `ArsinFreeNet-android-phone-tv-universal.apk` را نصب کنید.
- **Android TV**: فایل `ArsinFreeNet-android-phone-tv-universal.apk` (یا `armeabi-v7a` برای تلویزیون‌های ۳۲بیتی) را نصب کنید.

---

## 🛠️ ساخت از سورس (Build from Source)

```bash
git clone https://github.com/ArsinShaabani/ArsinFreeNet.git
cd ArsinFreeNet
flutter pub get
flutter test
```

برای فعال‌سازی ساخت خودکار (GitHub Actions) فایل‌های نصبی ویندوز، اندروید و تلویزیون اندروید:

```bash
gh auth refresh -s workflow
mkdir -p .github/workflows
cp ci_templates/*.yml .github/workflows/
git add .github/workflows && git commit -m "ci: enable automated multi-platform builds & releases" && git push
git tag v1.0.0 && git push origin v1.0.0
```

پس از اجرای این دستور، GitHub Actions به صورت خودکار هسته‌های رسمی `sing-box` و `hev-socks5-tunnel` را دانلود/کامپایل کرده و فایل‌های `ArsinFreeNet-windows-x64.zip` و `ArsinFreeNet-android-phone-tv-universal.apk` را در بخش **Releases** منتشر می‌کند.

---

## ❤️ هدف پروژه

**ArsinFreeNet** کاملاً رایگان و متن‌باز است و با هدف کمک به دسترسی آزاد، امن و پایدار مردم ایران به اینترنت آزاد توسعه یافته است. مشارکت (Pull Request / Issue) شما همیشه ارزشمند است!

## 📜 License

Licensed under the **GNU General Public License v3.0 (GPL-3.0)**.
