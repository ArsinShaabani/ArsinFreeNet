class AppStrings {
  final bool isFa;
  const AppStrings(this.isFa);

  // Branding & Navigation
  String get appName => 'ArsinFreeNet';
  String get appTagline => isFa
      ? 'آزادی اینترنت رایگان و متن‌باز برای همه'
      : 'Free, Open-Source Internet Freedom for Everyone';
  String get navHome => isFa ? 'خانه' : 'Home';
  String get navSubscriptions => isFa ? 'اشتراک‌ها' : 'Subscriptions';
  String get navSettings => isFa ? 'تنظیمات' : 'Settings';
  String get navLogs => isFa ? 'گزارش‌ها' : 'Logs';

  // Connection Status
  String get statusDisconnected => isFa ? 'متصل نیست' : 'Disconnected';
  String get statusConnecting => isFa ? 'در حال اتصال...' : 'Connecting...';
  String get statusConnected => isFa ? 'متصل شد' : 'Connected';
  String get statusDisconnecting =>
      isFa ? 'در حال قطع اتصال...' : 'Disconnecting...';
  String get statusError => isFa ? 'خطا در اتصال' : 'Connection Error';
  String get tapToConnect => isFa ? 'برای اتصال لمس کنید' : 'Tap to Connect';
  String get tapToDisconnect =>
      isFa ? 'برای قطع اتصال لمس کنید' : 'Tap to Disconnect';
  String get activeServer => isFa ? 'سرور فعال' : 'Active Server';
  String get noServerSelected =>
      isFa ? 'سروری انتخاب نشده است' : 'No server selected';
  String get selectFromSubs => isFa
      ? 'ابتدا از بخش اشتراک‌ها یک ساب اضافه کنید'
      : 'Add a subscription first to get started';

  // Traffic & Ping
  String get downloadSpeed => isFa ? 'دانلود لحظه‌ای' : 'Download';
  String get uploadSpeed => isFa ? 'آپلود لحظه‌ای' : 'Upload';
  String get totalDownload => isFa ? 'کل دانلود' : 'Total Download';
  String get totalUpload => isFa ? 'کل آپلود' : 'Total Upload';
  String get sessionDuration => isFa ? 'مدت اتصال' : 'Duration';
  String get checkPing => isFa ? 'تست پینگ' : 'Check Ping';
  String get pingAll => isFa ? 'پینگ همه' : 'Ping All';
  String get sortByPing => isFa ? 'مرتب‌سازی پینگ' : 'Sort by Ping';
  String get connectFastest => isFa ? 'اتصال به سریع‌ترین' : 'Connect Fastest';
  String get speedTest => isFa ? 'تست سرعت' : 'Speed Test';
  String get findBestWorking =>
      isFa ? 'یافتن بهترین کانفیگ‌ها' : 'Find Best Working';
  String get sortBySpeed => isFa ? 'مرتب‌سازی سرعت' : 'Sort by Speed';
  String get speedTestScopeTitle =>
      isFa ? 'انتخاب کانفیگ‌ها برای تست دانلود و آپلود' : 'Choose Configs to Speed Test';
  String get speedScopeAll => isFa ? 'همه کانفیگ‌ها' : 'All Configs';
  String get speedScopeGoodPing =>
      isFa ? 'فقط پینگ خوب (≤ 600ms)' : 'Good Ping Only (≤ 600ms)';
  String get speedScopeAllPinged =>
      isFa ? 'همه پینگ‌داده‌ها' : 'All Pinged (Reachable)';
  String get testingSpeed =>
      isFa ? 'در حال تست دانلود و آپلود...' : 'Testing Download & Upload...';
  String get findingBest => isFa
      ? 'در حال یافتن بهترین کانفیگ سالم...'
      : 'Finding best working configs...';
  String get verifiedWorking => isFa ? 'تأییدشده (سالم)' : 'Verified Working';
  String get testActiveSpeed =>
      isFa ? 'تست سرعت اتصال' : 'Speed Test Active';
  String get testingPing => isFa ? 'در حال تست پینگ...' : 'Testing ping...';
  String get latency => isFa ? 'پینگ' : 'Ping';

  // Subscriptions & Live GitHub Catalog
  String get addSub => isFa ? 'افزودن ساب' : 'Add Subscription';
  String get addSubFromGithub =>
      isFa ? 'افزودن از لیست زنده گیت‌هاب' : 'Add from Live GitHub List';
  String get addCustomSub =>
      isFa ? 'افزودن لینک دلخواه / کلیپ‌بورد' : 'Custom URL / Clipboard';
  String get githubCatalogTitle =>
      isFa ? 'اشتراک‌های رایگان همراه اول و ایرانسل' : 'Free MCI & Irancell Subscriptions';
  String get githubCatalogSubtitle => isFa
      ? 'اپراتور خود را انتخاب کنید (همراه اول یا ایرانسل) و اشتراک‌های دلخواه را اضافه کنید:'
      : 'Choose your operator (MCI or Irancell) and pick free subscriptions to add:';
  String get operatorMci => isFa ? 'همراه اول (MCI)' : 'MCI (Hamrah-e Aval)';
  String get operatorMtn => isFa ? 'ایرانسل (MTN)' : 'Irancell (MTN)';
  String get refreshCatalog => isFa ? 'بروزرسانی لیست' : 'Refresh List';
  String get selectRecommended => isFa ? 'انتخاب پیشنهادی' : 'Recommended';
  String get selectAll => isFa ? 'انتخاب همه' : 'Select All';
  String get clearSelection => isFa ? 'پاک کردن انتخاب' : 'Clear';
  String get addSelected => isFa ? 'افزودن انتخاب‌شده‌ها' : 'Add Selected';
  String get alreadyAdded => isFa ? 'اضافه شده' : 'Added';
  String get githubSource => isFa ? 'منبع گیت‌هاب' : 'GitHub Source';
  String get lastUpdated => isFa ? 'آخرین بروزرسانی' : 'Last Updated';
  String get syncedAt => isFa ? 'همگام‌سازی' : 'Synced';
  String get configsCount => isFa ? 'کانفیگ' : 'configs';
  String get updateSub => isFa ? 'بروزرسانی ساب' : 'Update';
  String get updateAllSubs => isFa ? 'بروزرسانی همه' : 'Update All';
  String get deleteSub => isFa ? 'حذف اشتراک' : 'Delete';
  String get noSubsTitle =>
      isFa ? 'هنوز اشتراکی اضافه نشده' : 'No Subscriptions Yet';
  String get noSubsDesc => isFa
      ? 'دکمه «افزودن ساب» را بزنید تا لیست زنده گیت‌هاب خوانده شود و اشتراک‌های دلخواه خود را اضافه کنید.'
      : 'Tap "Add Subscription" to fetch the live GitHub catalog and choose your configs.';
  String get specialSniBypass =>
      isFa ? 'ویژه عبور از فیلترینگ SNI/CIDR' : 'SNI/CIDR Whitelist Bypass';
  String get tapSubToViewConfigs => isFa
      ? 'برای مشاهده کانفیگ‌ها کلیک کنید'
      : 'Tap to open configs';
  String get manualUrlLabel =>
      isFa ? 'لینک اشتراک یا کانفیگ مستقیم' : 'Subscription URL or Config URI';
  String get manualNameLabel =>
      isFa ? 'نام دلخواه اشتراک' : 'Custom Subscription Name';
  String get pasteFromClipboard => isFa ? 'جای‌گذاری از کلیپ‌بورد' : 'Paste';
  String get importNow => isFa ? 'افزودن' : 'Import';

  // Configs Page
  String get configsTitle => isFa ? 'کانفیگ‌های اشتراک' : 'Subscription Configs';
  String get searchConfigs =>
      isFa ? 'جستجوی سرور، کشور یا پروتکل...' : 'Search server, country or protocol...';
  String get allProtocols => isFa ? 'همه' : 'All';
  String get copiedUri => isFa ? 'لینک کانفیگ کپی شد' : 'Config URI copied';
  String get noConfigsFound =>
      isFa ? 'کانفیگی پیدا نشد' : 'No configs found';
  String get connect => isFa ? 'اتصال' : 'Connect';
  String get disconnect => isFa ? 'قطع اتصال' : 'Disconnect';

  // Settings (Hiddify-style sections)
  String get settingsGeneral => isFa ? 'عمومی' : 'General';
  String get settingsRouting => isFa ? 'مسیریابی و دور زدن' : 'Routing & Bypass';
  String get settingsDns => isFa ? 'تنظیمات DNS' : 'DNS Options';
  String get settingsInbound =>
      isFa ? 'حالت سرویس و پورت‌ها' : 'Service Mode & Inbounds';
  String get settingsTlsTricks =>
      isFa ? 'ترفندهای TLS (ضدفیلتر)' : 'TLS Tricks (Anti-Censorship)';
  String get settingsAutoSelect =>
      isFa ? 'پینگ و انتخاب خودکار' : 'Ping & Auto-Select';
  String get settingsSubscriptions =>
      isFa ? 'اشتراک و کاتالوگ' : 'Subscriptions & Catalog';
  String get settingsAdvanced =>
      isFa ? 'پیشرفته، بکاپ و ارتقا' : 'Advanced, Backup & Updates';

  String get language => isFa ? 'زبان برنامه' : 'Language';
  String get theme => isFa ? 'پوسته ظاهری' : 'Theme';
  String get themeDark => isFa ? 'تاریک (پیش‌فرض)' : 'Dark';
  String get themeAmoled => isFa ? 'مشکی AMOLED' : 'AMOLED Black';
  String get themeLight => isFa ? 'روشن' : 'Light';
  String get themeSystem => isFa ? 'هماهنگ با سیستم' : 'System';
  String get regionPreset => isFa ? 'منطقه (پیش‌تنظیم مسیریابی)' : 'Region Preset';
  String get regionIran => isFa ? 'ایران (عبور مستقیم سایت‌های .ir)' : 'Iran (Bypass .ir & Local)';
  String get regionRussia => isFa ? 'روسیه' : 'Russia';
  String get regionChina => isFa ? 'چین' : 'China';
  String get regionGlobal => isFa ? 'جهانی (بدون استثنا)' : 'Global (Proxy All)';
  String get serviceMode => isFa ? 'حالت اتصال' : 'Service Mode';
  String get modeVpn => isFa ? 'حالت VPN کامل (TUN)' : 'VPN Mode (TUN)';
  String get modeSystemProxy =>
      isFa ? 'پروکسی سیستم (بدون نیاز به ادمین)' : 'System Proxy (No Admin)';
  String get modeProxyOnly => isFa ? 'فقط پروکسی محلی' : 'Proxy Only';
  String get autoConnect => isFa ? 'اتصال خودکار هنگام اجرا' : 'Auto-Connect on Start';
  String get tvMode => isFa ? 'حالت تلویزیون اندروید (TV)' : 'Android TV Mode';
  String get bypassLan => isFa ? 'عبور مستقیم شبکه محلی (LAN)' : 'Bypass LAN';
  String get bypassLocalRegion =>
      isFa ? 'عبور مستقیم دامنه‌های منطقه انتخابی' : 'Bypass Selected Region Domains';
  String get blockAds => isFa ? 'مسدودسازی تبلیغات' : 'Block Ads';
  String get blockQuic => isFa ? 'مسدودسازی QUIC (UDP 443)' : 'Block QUIC';
  String get ipv6Mode => isFa ? 'وضعیت IPv6' : 'IPv6 Mode';
  String get remoteDns => isFa ? 'DNS از راه دور (DoH/UDP)' : 'Remote DNS';
  String get directDns => isFa ? 'DNS مستقیم' : 'Direct DNS';
  String get fakeDns => isFa ? 'فعال‌سازی FakeDNS' : 'Enable FakeDNS';
  String get mixedPort => isFa ? 'پورت پروکسی ترکیبی (Mixed)' : 'Mixed Proxy Port';
  String get clashApiPort => isFa ? 'پورت Clash API' : 'Clash API Port';
  String get strictRoute => isFa ? 'مسیریابی سخت‌گیرانه (Strict Route)' : 'Strict Route';
  String get enableTlsFragment =>
      isFa ? 'فعال‌سازی TLS Fragment' : 'Enable TLS Fragment';
  String get tlsFragmentDesc => isFa
      ? 'تکه‌تکه کردن بسته‌های TLS برای عبور از فیلترینگ شدید ایران'
      : 'Splits TLS ClientHello packets to bypass deep packet inspection';
  String get tlsFragmentSize => isFa ? 'اندازه قطعه (بایت)' : 'Fragment Size (bytes)';
  String get tlsFragmentSleep => isFa ? 'تاخیر قطعه (میلی‌ثانیه)' : 'Fragment Sleep (ms)';
  String get mixedSniCase => isFa ? 'ترکیب حروف SNI' : 'Mixed SNI Case';
  String get tlsPadding => isFa ? 'پدینگ TLS' : 'TLS Padding';
  String get maxConfigsPerSub =>
      isFa ? 'حداکثر کانفیگ در هر اشتراک' : 'Max Configs per Subscription';
  String get catalogRepo => isFa ? 'مخزن کاتالوگ گیت‌هاب' : 'GitHub Catalog Repo';
  String get checkUpdates => isFa ? 'بررسی بروزرسانی برنامه' : 'Check for App Updates';
  String get upToDate => isFa ? 'برنامه کاملاً بروز است' : 'App is up to date';
  String get updateAvailable =>
      isFa ? 'نسخه جدید آماده نصب است!' : 'New version available!';
  String get downloadUpdate => isFa ? 'دانلود نسخه جدید' : 'Download Update';
  String get exportBackup => isFa ? 'کپی پشتیبان تنظیمات (JSON)' : 'Copy Backup JSON';
  String get backupCopied =>
      isFa ? 'پشتیبان تنظیمات در کلیپ‌بورد کپی شد' : 'Backup JSON copied to clipboard';
  String get resetSettings => isFa ? 'بازنشانی تنظیمات' : 'Reset Settings';
  String get openGithub => isFa ? 'مشاهده در گیت‌هاب' : 'View on GitHub';
  String get clearLogs => isFa ? 'پاک کردن گزارش‌ها' : 'Clear Logs';
  String get copyLogs => isFa ? 'کپی گزارش‌ها' : 'Copy Logs';
  String get close => isFa ? 'بستن' : 'Close';
  String get cancel => isFa ? 'انصراف' : 'Cancel';
  String get save => isFa ? 'ذخیره' : 'Save';
  String get retry => isFa ? 'تلاش مجدد' : 'Retry';
  String get freeForIranBanner => isFa
      ? 'ساخته‌شده با عشق برای دسترسی آزاد و رایگان مردم ایران به اینترنت آزاد'
      : 'Built free & open-source to help people in Iran reach the free internet';
}
