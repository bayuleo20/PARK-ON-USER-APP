/// Uang dari backend selalu rupiah integer: 50000 -> "Rp50.000".
String rupiah(int n) {
  final digits = n.abs().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');
  return '${n < 0 ? '-' : ''}Rp$digits';
}

/// Plat yang diketik pengguna, dengan atau tanpa spasi -> "N 1234 AB". Backend tetap memvalidasi.
String cleanPlate(String input) => formatPlate(input.toUpperCase().replaceAll(RegExp('[^A-Z0-9]+'), ' ').trim());

/// "N1234AB" -> "N 1234 AB".
String formatPlate(String plate) {
  final m = RegExp(r'^([A-Z]{1,2})(\d{1,4})([A-Z]{0,3})$').firstMatch(plate.replaceAll(RegExp(r'\s+'), ''));
  if (m == null) return plate;
  return [m[1]!, m[2]!, m[3]!].where((s) => s.isNotEmpty).join(' ');
}

/// Nomor HP Indonesia -> E.164 (+62...). Null jika tidak valid. Aturannya sama dengan web pengguna.
String? toE164(String input) {
  var d = input.trim().replaceAll(RegExp(r'[\s().-]'), '');
  if (d.startsWith('+')) {
    d = d.substring(1);
  } else if (d.startsWith('0')) {
    d = '62${d.substring(1)}';
  } else if (d.startsWith('8')) {
    d = '62$d';
  }
  return RegExp(r'^[1-9][0-9]{7,14}$').hasMatch(d) ? '+$d' : null;
}

/// "+6281234567890" -> "0812-3456-7890". Nomor yang disamarkan server ("+62812****7890") ikut dirapikan.
String formatPhone(String e164) {
  if (!e164.startsWith('+62')) return e164;
  final local = '0${e164.substring(3)}';
  final m = RegExp(r'^(.{4})(.{4})(.+)$').firstMatch(local);
  return m == null ? local : '${m[1]}-${m[2]}-${m[3]}';
}

/// Email yang dirapikan, atau null jika jelas salah ketik. Server tetap memvalidasi.
String? cleanEmail(String input) {
  final e = input.trim().toLowerCase();
  return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(e) ? e : null;
}

const _days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
const _months = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', //
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

/// "Selasa, 22 Desember 2026"
String longDate(DateTime d) => '${_days[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]} ${d.year}';

/// "22 Desember 2026"
String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// "14.05"
String clockTime(DateTime d) => '${_two(d.hour)}.${_two(d.minute)}';

/// Tanggal kalender untuk API: "2026-12-22".
String isoDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

/// Selisih hari kalender. Lewat UTC supaya tidak terpengaruh pergantian jam.
int daysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// "Hari ini", "Besok", atau tanggal lengkap.
String dayLabel(DateTime d, DateTime now) => switch (daysBetween(now, d)) {
      0 => 'Hari ini',
      1 => 'Besok',
      _ => longDate(d),
    };

/// "1 jam 20 menit"
String durationText(Duration d) {
  if (d.inMinutes < 1) return 'Kurang dari 1 menit';
  final h = d.inHours, m = d.inMinutes % 60;
  return [if (h > 0) '$h jam', if (m > 0) '$m menit'].join(' ');
}

String _two(int n) => n.toString().padLeft(2, '0');
