# Changelog

All notable changes to **ArsinFreeNet** will be documented in this file.

## [1.2.0] - 2026-12-23
### Fixed
- **VPN Connectivity Fixed on Both Windows & Android**:
  - Removed blocking remote `.srs` GeoIP/GeoSite downloads (eliminated duplicate toggle); replaced with instant 100% offline Iran `.ir` + 55+ Iranian banking/shopping/streaming/telecom domains, Microsoft bypass, and Ads blocking (`sing-box` starts in 0.04s).
  - Fixed Android standalone `libsingbox.so` DNS failure (auto-detects active ISP/Wi-Fi IPv4 DNS via `ConnectivityManager` instead of non-existent `/etc/resolv.conf`).
  - Added Windows WinINET `InternetSetOptionW` broadcast so System Proxy applies instantaneously across Chrome, Edge, Telegram, and all apps.
  - Default connection test URL updated to `http://captive.apple.com/hotspot-detect.html` with `5000ms` timeout.
- **Windows In-App Auto-Updater & Setup Installer**:
  - Added real Inno Setup Windows installer (`ArsinFreeNet-Setup-windows-x64.exe`) with silent in-place auto-upgrade & automatic relaunch.
- **Permanent Release-Signed Android APKs**:
  - Signed all Android Phone & TV APKs with a permanent RSA 2048-bit release keystore (v1+v2+v3) so in-app upgrades install cleanly without "App not installed" signature mismatches.
- **Android TV D-Pad Navigation**:
  - Rebuilt Subscription Configs action bar (`Ping All`, `Sort by Ping`, `Connect Fastest`) and protocol filters with dedicated `FocusTraversalGroup` + `TvFocusCard` buttons so remote controls reach every action effortlessly.
- **Cleaner Settings Menu**:
  - All collapsible settings sections now start collapsed by default and expand on click.

## [1.1.0] - 2026-12-23
### Fixed
- **Android VPN No-Internet Root-Cause Fix**:
  - Switched default direct DNS to `local` (ISP system resolver, never blocked on Iranian mobile/Wi-Fi ISPs).
  - Drained `libsingbox.so` stdout/stderr on a dedicated daemon thread in `ArsinVpnService` (prevented 64KB Android pipe buffer deadlock) and exposed live Android core logs to the app.
  - Verified `127.0.0.1:<mixedPort>` readiness before opening the Android `VpnService` TUN interface (no more silent dead VPN states).
  - Tuned `hev-socks5-tunnel` (`10.10.14.1/30`, MTU `8500`, 300s TCP / 60s UDP timeouts, optional SOCKS5 auth, and `setUnderlyingNetworks(null)` for smooth Wi-Fi/Cellular handoffs).
- **Accurate Traffic Accounting**: Fixed lifetime byte compounding bug; now polls exact cumulative byte counters from `sing-box` Clash API `/connections` and adds a 1-tap Reset Stats action.
- **Real End-to-End VPN Ping**: Replaced fake TCP SYN ping with an ephemeral `sing-box` URL-test core on both Windows and Android (Phone & TV) that verifies real HTTP 204 internet connectivity through every protocol.

### Added
- **Ancient Persian × Avenerix Brand Identity**: Custom brushed-platinum winged Persian arch & Persepolis lotus emblem across Windows `.ico`, Android mipmaps, Android TV Leanback banner, in-app header, and README.
- **Keep-Alive & Auto-Reconnect Watchdog**: Dialer TCP keep-alive (`30s`/`15s`), WireGuard persistent keepalive (`25s`), and 25s live tunnel health probes with automatic reconnect & smart sibling failover.
- **Default 100 Configs per Subscription**: Fast, lightweight syncing and rapid real URL-test pinging.
- **Separate Android & Windows CI/CD Templates**: `ci_templates/release-android.yml` and `ci_templates/release-windows.yml`.

## [1.0.0] - 2026-12-22
### Added
- Full bilingual Persian (RTL with bundled Vazirmatn font) and English (LTR) interface.
- Cross-platform support for Windows x64, Android Phones, and Android TV (Leanback launcher, TV banner, D-Pad focus navigation).
- Live GitHub subscription catalog integration with `aneek0/goida-vpn-configs`, displaying GitHub source names and last updated timestamps alongside each entry.
- Multi-select catalog picker + custom URL / clipboard import.
- Dedicated Subscription Configs page with search, protocol filters, single & batch ping testing, sort by ping, and connect-fastest.
- Universal VPN URI parser & `sing-box` 1.14 config compiler supporting VLESS (Reality/TLS/WS/gRPC), VMess, Trojan, Shadowsocks, Hysteria2, Hysteria, TUIC, WireGuard, SOCKS5, HTTP, and SSH.
- Real-time upload/download speed sparkline chart and session/lifetime total traffic counters.
- Hiddify-inspired Settings: General, Service Mode & Inbounds, Routing & Iran Bypass, DNS, TLS Tricks (Fragment), Subscriptions, Advanced, Backup JSON, and GitHub Releases Update Checker.
- Automated GitHub Actions CI & Release workflows for Windows x64 and Android Phone/TV APKs.
