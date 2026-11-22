// חיבור לשרת בגוגל (Apps Script). כל בקשה היא POST עם JSON כטקסט (בלי preflight של CORS).
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';

class ApiError implements Exception {
  final String code, message;
  ApiError(this.code, this.message);
  @override
  String toString() => message;
}

class Api {
  String pin = '';

  Future<Map<String, dynamic>> call(String op, [Map<String, dynamic>? extra]) async {
    if (!kApiUrl.endsWith('/exec')) {
      throw ApiError('no_server', 'האפליקציה עוד לא מחוברת לשרת');
    }
    final body = jsonEncode({'op': op, 'pw': pin, ...?extra});
    http.Response res;
    try {
      res = await http
          .post(Uri.parse(kApiUrl), headers: {'Content-Type': 'text/plain;charset=utf-8'}, body: body)
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      throw ApiError('network', 'אין חיבור לשרת - בדוק אינטרנט ונסה שוב');
    }
    final Map<String, dynamic> j;
    try {
      j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw ApiError('bad_response', 'תשובה לא תקינה מהשרת');
    }
    if (j['ok'] != true) {
      final code = '${j['error']}';
      const msg = {
        'bad_password': 'קוד שגוי',
        'locked': 'יותר מדי ניסיונות - נעול ל-15 דקות',
        'already_applied': 'כבר נכנס לטבלה',
      };
      throw ApiError(code, msg[code] ?? 'שגיאה: $code');
    }
    return j;
  }
}

// ---- מודל: יום בטבלה (מה שהמחשב שלח לשרת) ושינוי ממתין
double? numOf(dynamic v) => v == null || v == '' ? null : (v is num ? v.toDouble() : double.tryParse('$v'));

class Block {
  final double? guests, hours, catering, food, total;
  final bool counted;
  Block.fromJson(Map<String, dynamic>? j)
    : guests = numOf(j?['guests']),
      hours = numOf(j?['hours']),
      catering = numOf(j?['catering']),
      food = numOf(j?['food']),
      total = numOf(j?['total']),
      counted = j?['counted'] == true || j?['counted'] == 1;
}

class Edit {
  final String id, date, block, field, status, note;
  final dynamic value;
  Edit.fromJson(Map<String, dynamic> j)
    : id = '${j['id']}',
      date = '${j['date']}',
      block = '${j['block']}',
      field = '${j['field']}',
      status = '${j['status']}',
      note = '${j['note'] ?? ''}',
      value = j['value'];
  bool get pending => status == 'ממתין';
}

class MonthData {
  final String ym, updated;
  final List<String> months;
  final Map<String, Map<String, Block>> days;
  final List<Edit> edits;
  MonthData.fromJson(Map<String, dynamic> j)
    : ym = '${j['ym']}',
      updated = '${j['updated'] ?? ''}',
      months = [for (final m in (j['months'] as List? ?? [])) '$m'],
      days = {
        for (final e in ((j['days'] as Map?) ?? {}).entries)
          '${e.key}': {
            'breakfast': Block.fromJson((e.value as Map?)?['breakfast'] as Map<String, dynamic>?),
            'dinner': Block.fromJson((e.value as Map?)?['dinner'] as Map<String, dynamic>?),
          },
      },
      edits = [for (final e in (j['edits'] as List? ?? [])) Edit.fromJson(e as Map<String, dynamic>)];

  Block block(String date, String b) => days[date]?[b] ?? Block.fromJson(null);
  List<Edit> pendingOf(String date, [String? b]) =>
      edits.where((e) => e.pending && e.date == date && (b == null || e.block == b)).toList();
}
