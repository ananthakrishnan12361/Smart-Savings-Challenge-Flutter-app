import 'dart:convert';

Map<String, dynamic> decodeJsonMap(String source) {
  if (source.isEmpty) return {};
  try {
    final v = jsonDecode(source);
    return v is Map<String, dynamic> ? v : {};
  } catch (_) {
    return {};
  }
}

String encodeJson(Object? value) => jsonEncode(value);
