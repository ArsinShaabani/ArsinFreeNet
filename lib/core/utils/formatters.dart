import 'dart:math';

class Formatters {
  Formatters._();

  static String formatBytes(int bytes, {bool persian = false}) {
    if (bytes <= 0) return persian ? '۰ B' : '0 B';
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    final exp = (log(bytes) / log(1024)).floor().clamp(0, units.length - 1);
    final value = bytes / pow(1024, exp);
    final formatted =
        value >= 100 ? value.toStringAsFixed(0) : value.toStringAsFixed(1);
    final text = '$formatted ${units[exp]}';
    return persian ? toPersianDigits(text) : text;
  }

  static String formatSpeed(int bytesPerSec, {bool persian = false}) {
    if (bytesPerSec <= 0) return persian ? '۰ B/s' : '0 B/s';
    return '${formatBytes(bytesPerSec, persian: persian)}/s';
  }

  static String formatDuration(Duration duration, {bool persian = false}) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    final text = '$hours:$minutes:$seconds';
    return persian ? toPersianDigits(text) : text;
  }

  static String formatPing(int? pingMs, {bool persian = false}) {
    if (pingMs == null) return '--';
    if (pingMs < 0) return persian ? 'خطا' : 'Timeout';
    final text = '${pingMs}ms';
    return persian ? toPersianDigits(text) : text;
  }

  static String formatMbps(double? mbps, {bool persian = false}) {
    if (mbps == null) return '--';
    if (mbps < 0) return persian ? 'خطا' : 'Fail';
    final formatted = mbps >= 100
        ? mbps.toStringAsFixed(0)
        : (mbps >= 10 ? mbps.toStringAsFixed(1) : mbps.toStringAsFixed(2));
    final text = '$formatted Mbps';
    return persian ? toPersianDigits(text) : text;
  }

  static String toPersianDigits(String input) {
    const en = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    var output = input;
    for (var i = 0; i < en.length; i++) {
      output = output.replaceAll(en[i], fa[i]);
    }
    return output;
  }

  static String formatRelativeTime(DateTime? dt, {bool persian = false}) {
    if (dt == null) return persian ? 'نامشخص' : 'Unknown';
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) {
      return persian ? 'لحظاتی پیش' : 'Just now';
    }
    if (diff.inMinutes < 60) {
      final m = diff.inMinutes;
      return persian ? '${toPersianDigits('$m')} دقیقه پیش' : '${m}m ago';
    }
    if (diff.inHours < 24) {
      final h = diff.inHours;
      return persian ? '${toPersianDigits('$h')} ساعت پیش' : '${h}h ago';
    }
    final d = diff.inDays;
    return persian ? '${toPersianDigits('$d')} روز پیش' : '${d}d ago';
  }
}
