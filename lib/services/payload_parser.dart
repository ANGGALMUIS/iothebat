import 'dart:convert';

/// Ambil angka dari payload.
/// Format utama JSON, mis. {"suhu": 28.5} atau {"value": 28.5}.
/// Angka polos ("28.5") tetap diterima supaya kompatibel dengan ESP lama.
double? parseNumber(String payload, List<String> keys) {
  try {
    final d = json.decode(payload);
    if (d is num) return d.toDouble();
    if (d is Map) {
      for (final k in keys) {
        final v = d[k];
        if (v is num) return v.toDouble();
        if (v is String) {
          final p = double.tryParse(v);
          if (p != null) return p;
        }
      }
      return null;
    }
    if (d is String) return double.tryParse(d);
    return null;
  } catch (_) {
    return double.tryParse(payload.trim());
  }
}

/// Ambil status LED dari payload: {"led":1}, {"led":true}, "1", "on".
bool? parseLed(String payload) {
  dynamic d;
  try {
    d = json.decode(payload);
  } catch (_) {
    d = payload.trim();
  }
  if (d is Map) d = d['led'];
  if (d is bool) return d;
  if (d is num) return d != 0;
  if (d is String) {
    final s = d.toLowerCase();
    if (s == '1' || s == 'on' || s == 'true') return true;
    if (s == '0' || s == 'off' || s == 'false') return false;
  }
  return null;
}
