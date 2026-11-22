// טבלת עלויות מזומ"ש - אפליקציה לטלפון (Flutter web, מותקנת במסך הבית של האייפון).
// מילוי: שעות עבודה, תעודות משלוח (עלות מזון), עלות קייטרינג (ערב) ותיקון כמות אורחים.
// השינויים נשמרים בשרת בגוגל ונכנסים לטבלה באקסל בהרצה הבאה של הכלי במחשב.
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

const kBrown = Color(0xFF7A3B1E);
const kGold = Color(0xFFE3BC3E);
const kBreakfast = Color(0xFFB8741A);
const kDinner = Color(0xFF2D3A55);
const kWarn = Color(0xFFFCEBC2);
const kWarnInk = Color(0xFF7A5A00);
const kDays = ['א׳', 'ב׳', 'ג׳', 'ד׳', 'ה׳', 'ו׳', 'ש׳'];
const kMonths = [
  'ינואר',
  'פברואר',
  'מרץ',
  'אפריל',
  'מאי',
  'יוני',
  'יולי',
  'אוגוסט',
  'ספטמבר',
  'אוקטובר',
  'נובמבר',
  'דצמבר',
];
const kField = {'guests': 'כמות אורחים', 'hours': 'שעות עבודה', 'catering': 'עלות קייטרינג', 'food_add': 'תעודות מזון'};

final api = Api();

void main() => runApp(const CostsApp());

class CostsApp extends StatelessWidget {
  const CostsApp({super.key});
  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) => ThemeData(
      colorScheme: b == Brightness.light
          ? ColorScheme.fromSeed(seedColor: kBrown, primary: kBrown, surface: Colors.white)
          : ColorScheme.fromSeed(seedColor: kBrown, brightness: Brightness.dark),
      scaffoldBackgroundColor: b == Brightness.light ? const Color(0xFFFAF7F0) : null,
      appBarTheme: const AppBarTheme(backgroundColor: kBrown, foregroundColor: Colors.white),
    );
    return MaterialApp(
      title: 'טבלת עלויות מזומ"ש',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      locale: const Locale('he', 'IL'),
      supportedLocales: const [Locale('he', 'IL')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate],
      home: const Gate(),
    );
  }
}

// ---------------------------------------------------------------- עזר
String iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String fmtN(double? v) {
  if (v == null) return '—';
  final s = v.round().abs().toString();
  final b = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

String fmtMoney(double? v) => v == null ? '—' : '₪${fmtN(v)}';

double? parseNum(String s) {
  s = s.replaceAll(RegExp(r'[₪,\s]'), '').replaceAll('−', '-');
  if (s.isEmpty) return null;
  return double.tryParse(s) ?? double.nan;
}

String nextRun() {
  final n = DateTime.now();
  final hrs = n.weekday == DateTime.friday ? [6, 8, 13, 16, 17] : [8, 13, 16, 17];
  for (final h in hrs) {
    if (h > n.hour) return 'היום ${h.toString().padLeft(2, '0')}:00';
  }
  return n.weekday == DateTime.thursday ? 'מחר 06:00' : 'מחר 08:00';
}

String fmtExact(double? v) {
  if (v == null) return '—';
  if (v == v.roundToDouble()) return fmtN(v);
  final parts = v.toStringAsFixed(2).split('.');
  return '${fmtN(double.parse(parts[0]))}.${parts[1]}';
}

String valueText(Edit e) =>
    e.value is List ? (e.value as List).map((x) => '₪${fmtExact(numOf(x))}').join(' + ') : fmtExact(numOf(e.value));

void toast(BuildContext c, String t) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t), behavior: SnackBarBehavior.floating));

// ---------------------------------------------------------------- כניסה
class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  final _pin = TextEditingController();
  bool _busy = true, _in = false;
  String _err = '';

  @override
  void initState() {
    super.initState();
    _auto();
  }

  Future<void> _auto() async {
    final p = (await SharedPreferences.getInstance()).getString('pin') ?? '';
    if (p.isEmpty) {
      setState(() => _busy = false);
      return;
    }
    await _login(p, silent: true);
  }

  Future<void> _login(String p, {bool silent = false}) async {
    setState(() {
      _busy = true;
      _err = '';
    });
    api.pin = p;
    try {
      await api.call('login');
      await (await SharedPreferences.getInstance()).setString('pin', p);
      setState(() => _in = true);
    } on ApiError catch (e) {
      if (e.code == 'bad_password') await (await SharedPreferences.getInstance()).remove('pin');
      if (!silent || e.code != 'bad_password') _err = e.message;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_in) {
      return HomeScreen(
        onLogout: () async {
          await (await SharedPreferences.getInstance()).remove('pin');
          setState(() {
            _in = false;
            _pin.clear();
          });
        },
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: Image.asset('assets/icon.png', width: 96, height: 96),
                ),
                const SizedBox(height: 14),
                Text(
                  'טבלת עלויות מזומ"ש',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: 240,
                  child: TextField(
                    controller: _pin,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    autofillHints: const [AutofillHints.password],
                    style: const TextStyle(fontSize: 22, letterSpacing: 6),
                    decoration: const InputDecoration(hintText: 'קוד כניסה', border: OutlineInputBorder()),
                    onSubmitted: (v) => _login(v.trim()),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: 240,
                  height: 48,
                  child: FilledButton(
                    onPressed: _busy ? null : () => _login(_pin.text.trim()),
                    child: _busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('כניסה'),
                  ),
                ),
                const SizedBox(height: 10),
                Text(_err, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- מסך חודש (לוח שנה)
const kDone = Color(0xFF2F7D4A);
const kPartial = Color(0xFFD4991E);
const kMissing = Color(0xFFC0392B);

enum Fill { done, partial, missing, future, none }

/// מצב המילוי של חלק יום: שעות + מזון = הושלם. יום שעבר בלי אורחים ובלי נתונים - אין מה למלא.
Fill fillOf(Block b, bool past) {
  if (!past) return Fill.future;
  final n = [b.hours, b.food].where((x) => x != null).length;
  if (n == 2) return Fill.done;
  if (n == 0 && (b.guests ?? 0) == 0) return Fill.none;
  return n == 1 ? Fill.partial : Fill.missing;
}

Color fillColor(Fill f, ColorScheme cs) => switch (f) {
  Fill.done => kDone,
  Fill.partial => kPartial,
  Fill.missing => kMissing,
  _ => cs.outlineVariant,
};

List<String> missingOf(Block b, {bool dinner = false}) => [if (b.hours == null) 'שעות', if (b.food == null) 'מזון'];

class HomeScreen extends StatefulWidget {
  final VoidCallback onLogout;
  const HomeScreen({super.key, required this.onLogout});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _ym = iso(DateTime.now()).substring(0, 7);
  MonthData? _data;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final j = await api.call('month', {'ym': _ym});
      if (mounted) setState(() => _data = MonthData.fromJson(j));
    } on ApiError catch (e) {
      if (e.code == 'bad_password') return widget.onLogout();
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _shift(int k) {
    final y = int.parse(_ym.substring(0, 4)), m = int.parse(_ym.substring(5));
    final d = DateTime(y, m + k, 1);
    setState(() {
      _ym = iso(d).substring(0, 7);
      _data = null;
    });
    _refresh();
  }

  Future<void> _open(DateTime day) async {
    final d = _data;
    if (d == null) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DayScreen(date: day, data: d),
      ),
    );
    if (changed == true) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final cs = Theme.of(context).colorScheme;
    final upd = d == null || d.updated.isEmpty ? null : DateTime.tryParse(d.updated)?.toLocal();
    final y = int.parse(_ym.substring(0, 4)), m = int.parse(_ym.substring(5));
    final now = DateTime.now(), today = iso(now);
    final thisMonth = _ym == today.substring(0, 7);
    // אפשר לנווט רק בטווח שהמחשב שולח (חודש קודם עד חודש הבא)
    final months = [...?d?.months]..sort();
    final canPrev = months.isEmpty || months.first.compareTo(_ym) < 0;
    final canNext = months.isEmpty || months.last.compareTo(_ym) > 0;

    double tb = 0, td = 0, cb = 0, cd = 0;
    var missingDays = 0;
    if (d != null) {
      d.days.forEach((key, day) {
        final b = day['breakfast']!, dn = day['dinner']!;
        if (b.counted) {
          tb += b.guests ?? 0;
          cb += b.total ?? 0;
        }
        if (dn.counted) {
          td += dn.guests ?? 0;
          cd += dn.total ?? 0;
        }
        final past = key.compareTo(today) <= 0;
        final fb = fillOf(b, past), fd = fillOf(dn, past);
        if ({fb, fd}.any((f) => f == Fill.partial || f == Fill.missing)) missingDays++;
      });
    }
    final pend = d?.edits.where((e) => e.pending).length ?? 0;
    String per(double c, double g) => g > 0 ? '₪${(c / g).toStringAsFixed(2)}' : '—';

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset('assets/icon.png', width: 32, height: 32),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('טבלת עלויות', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                  Text(
                    upd == null
                        ? 'ממתין לנתונים מהמחשב'
                        : 'עודכן ${upd.day}/${upd.month} · ${upd.hour.toString().padLeft(2, '0')}:${upd.minute.toString().padLeft(2, '0')}',
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(tooltip: 'רענון', onPressed: _loading ? null : _refresh, icon: const Icon(Icons.refresh)),
          IconButton(tooltip: 'יציאה', onPressed: widget.onLogout, icon: const Icon(Icons.logout)),
        ],
        bottom: _loading
            ? const PreferredSize(preferredSize: Size.fromHeight(3), child: LinearProgressIndicator(minHeight: 3))
            : null,
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            // ---- מעבר בין חודשים
            Row(
              children: [
                IconButton.filledTonal(
                  tooltip: 'החודש הקודם',
                  onPressed: canPrev && !_loading ? () => _shift(-1) : null,
                  icon: const Icon(Icons.chevron_right),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text('${kMonths[m - 1]} $y', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
                      Text(
                        d == null
                            ? ' '
                            : (missingDays == 0 ? 'כל הימים שעברו מלאים' : '$missingDays ימים עם נתונים חסרים'),
                        style: TextStyle(fontSize: 13, color: missingDays == 0 ? kDone : kMissing),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'החודש הבא',
                  onPressed: canNext && !_loading ? () => _shift(1) : null,
                  icon: const Icon(Icons.chevron_left),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (d != null && thisMonth) ...[
              _TodayCard(date: now, data: d, onOpen: () => _open(DateTime(now.year, now.month, now.day))),
              const SizedBox(height: 14),
            ],
            Row(
              children: [
                Expanded(
                  child: _Kpi('סועדי בוקר', fmtN(tb), 'לאורח ${per(cb, tb)}', kBreakfast, Icons.wb_sunny_outlined),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Kpi('סועדי ערב', fmtN(td), 'לאורח ${per(cd, td)}', kDinner, Icons.nightlight_outlined),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (d != null)
              _Calendar(year: y, month: m, data: d, today: today, onTap: _open)
            else
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              ),
            const SizedBox(height: 10),
            const _Legend(),
            if (pend > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: kWarn, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  children: [
                    const Icon(Icons.schedule, color: kWarnInk, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$pend שינויים ממתינים - ייכנסו לטבלה בהרצה הבאה (${nextRun()})',
                        style: const TextStyle(color: kWarnInk),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              'נספרים = ימים שנכנסים לסיכום בטבלה (לפחות שני נתונים מלאים)',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final String k, v, s;
  final Color c;
  final IconData icon;
  const _Kpi(this.k, this.v, this.s, this.c, this.icon);
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark && c == kDinner ? const Color(0xFF9FB1D8) : c;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: ink),
              const SizedBox(width: 6),
              Text(k, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            v,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            s,
            style: TextStyle(fontSize: 12.5, color: ink, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  final DateTime date;
  final MonthData data;
  final VoidCallback onOpen;
  const _TodayCard({required this.date, required this.data, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final key = iso(date);
    final b = data.block(key, 'breakfast'), dn = data.block(key, 'dinner');
    final pend = data.pendingOf(key).length;
    Widget row(String label, IconData icon, Block blk) {
      final miss = missingOf(blk);
      final none = fillOf(blk, true) == Fill.none;
      final ok = miss.isEmpty || none;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Icon(icon, color: Colors.white70, size: 18),
            const SizedBox(width: 8),
            SizedBox(
              width: 38,
              child: Text(
                label,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
            Text('${fmtN(blk.guests)} אורחים', style: const TextStyle(color: Colors.white70)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: ok ? const Color(0x3346C37A) : const Color(0x33FFD166),
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                none ? 'אין אורחים' : (ok ? 'הושלם' : 'חסר: ${miss.join(', ')}'),
                style: TextStyle(color: ok ? const Color(0xFFB8F0CC) : const Color(0xFFFFE29A), fontSize: 12.5),
              ),
            ),
          ],
        ),
      );
    }

    return Material(
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF8A4524), Color(0xFF5C2A14)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        ),
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'היום · יום ${kDays[date.weekday % 7]} ${date.day}/${date.month}',
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    if (pend > 0)
                      Text('$pend ממתינים', style: const TextStyle(color: Color(0xFFFFE29A), fontSize: 12.5)),
                  ],
                ),
                const SizedBox(height: 8),
                row('בוקר', Icons.wb_sunny_outlined, b),
                row('ערב', Icons.nightlight_outlined, dn),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: kGold, foregroundColor: const Color(0xFF3B2410)),
                    onPressed: onOpen,
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('מילוי נתוני היום', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Calendar extends StatelessWidget {
  final int year, month;
  final MonthData data;
  final String today;
  final void Function(DateTime) onTap;
  const _Calendar({
    required this.year,
    required this.month,
    required this.data,
    required this.today,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final first = DateTime(year, month, 1);
    final lead = first.weekday % 7; // ראשון = 0, עמודה ימנית (RTL)
    final n = DateTime(year, month + 1, 0).day;
    final cells = <Widget>[
      for (var i = 0; i < lead; i++) const SizedBox.shrink(),
      for (var k = 1; k <= n; k++) _DayCell(date: DateTime(year, month, k), data: data, today: today, onTap: onTap),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        children: [
          Row(
            children: [
              for (final dname in kDays)
                Expanded(
                  child: Center(
                    child: Text(
                      dname,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            childAspectRatio: .78,
            children: cells,
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime date;
  final MonthData data;
  final String today;
  final void Function(DateTime) onTap;
  const _DayCell({required this.date, required this.data, required this.today, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final key = iso(date);
    final isToday = key == today, past = key.compareTo(today) <= 0;
    final fb = fillOf(data.block(key, 'breakfast'), past), fd = fillOf(data.block(key, 'dinner'), past);
    final pend = data.pendingOf(key).isNotEmpty;
    Widget bar(Fill f) => Expanded(
      child: Container(
        height: 5,
        margin: const EdgeInsets.symmetric(horizontal: 1.5),
        decoration: BoxDecoration(
          color: f == Fill.future || f == Fill.none ? Colors.transparent : fillColor(f, cs),
          border: f == Fill.future || f == Fill.none ? Border.all(color: cs.outlineVariant) : null,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
    return Material(
      color: isToday ? kGold.withValues(alpha: .16) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: isToday ? const BorderSide(color: kGold, width: 1.6) : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => onTap(date),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 7),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Text(
                    '${date.day}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                      color: past ? cs.onSurface : cs.onSurfaceVariant,
                    ),
                  ),
                  if (pend)
                    const PositionedDirectional(
                      top: -2,
                      end: -9,
                      child: CircleAvatar(radius: 3.5, backgroundColor: kGold),
                    ),
                ],
              ),
              const Spacer(),
              Row(children: [bar(fb), bar(fd)]),
            ],
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget item(Color c, String t, {bool outline = false}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 6,
          decoration: BoxDecoration(
            color: outline ? Colors.transparent : c,
            border: outline ? Border.all(color: cs.outlineVariant) : null,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(t, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
      ],
    );
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 6,
      children: [
        Text('פס ימני = בוקר · שמאלי = ערב', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
        item(kDone, 'הושלם'),
        item(kPartial, 'חלקי'),
        item(kMissing, 'חסר'),
        item(cs.outlineVariant, 'עתידי / אין', outline: true),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(radius: 3.5, backgroundColor: kGold),
            const SizedBox(width: 5),
            Text('ממתין לעדכון', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
          ],
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- מסך יום
class DayScreen extends StatefulWidget {
  final DateTime date;
  final MonthData data;
  const DayScreen({super.key, required this.date, required this.data});
  @override
  State<DayScreen> createState() => _DayScreenState();
}

class _DayScreenState extends State<DayScreen> {
  late String _block;
  late MonthData _data;
  final _guests = TextEditingController(), _hours = TextEditingController(), _catering = TextEditingController();
  final List<TextEditingController> _notes = [TextEditingController()];
  bool _busy = false, _changed = false;

  String get _key => iso(widget.date);

  @override
  void initState() {
    super.initState();
    _data = widget.data;
    _block = DateTime.now().hour >= 15 && _key == iso(DateTime.now()) ? 'dinner' : 'breakfast';
  }

  void _clear() {
    for (final c in [_guests, _hours, _catering]) {
      c.clear();
    }
    _notes
      ..clear()
      ..add(TextEditingController());
  }

  Future<void> _reload() async {
    final j = await api.call('month', {'ym': _key.substring(0, 7)});
    setState(() => _data = MonthData.fromJson(j));
  }

  Future<void> _save() async {
    final edits = <Map<String, dynamic>>[];
    final fields = [(_guests, 'guests'), (_hours, 'hours'), if (_block == 'dinner') (_catering, 'catering')];
    for (final (c, f) in fields) {
      final v = parseNum(c.text);
      if (v == null) continue;
      if (v.isNaN || v < 0) return toast(context, '${kField[f]}: מספר לא תקין');
      edits.add({'date': _key, 'block': _block, 'field': f, 'value': v});
    }
    final notes = [for (final c in _notes) parseNum(c.text)].whereType<double>().toList();
    if (notes.any((x) => x.isNaN || x == 0)) return toast(context, 'סכום תעודה לא תקין');
    if (notes.isNotEmpty) edits.add({'date': _key, 'block': _block, 'field': 'food_add', 'value': notes});
    if (edits.isEmpty) return toast(context, 'לא הוזן שום שינוי');
    setState(() => _busy = true);
    try {
      await api.call('save', {'edits': edits});
      _changed = true;
      _clear();
      await _reload();
      if (mounted) toast(context, 'נשמר - ייכנס לטבלה בהרצה הבאה (${nextRun()})');
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel(Edit e) async {
    setState(() => _busy = true);
    try {
      await api.call('cancel', {'id': e.id});
      _changed = true;
      await _reload();
      if (mounted) toast(context, 'השינוי בוטל');
    } on ApiError catch (err) {
      if (mounted) toast(context, err.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final v = _data.block(_key, _block);
    final d = widget.date;
    String now(double? x, {bool money = false}) =>
        'עכשיו בטבלה: ${x == null ? 'ריק' : (money ? fmtMoney(x) : fmtN(x))}';
    Widget field(String label, TextEditingController c, String hint) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(hint, style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
          const SizedBox(height: 6),
          TextField(
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            style: const TextStyle(fontSize: 18),
            decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
          ),
        ],
      ),
    );
    final pend = _data.pendingOf(_key, _block);
    final done = _data.edits.where((e) => !e.pending && e.date == _key && e.block == _block).toList();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'חזרה',
            icon: const Icon(Icons.arrow_forward),
            onPressed: () => Navigator.of(context).pop(_changed),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'יום ${kDays[d.weekday % 7]} ${d.day}/${d.month}/${d.year}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                'נכנס לטבלה בהרצה הבאה במחשב (${nextRun()})',
                style: const TextStyle(fontSize: 12.5, color: Colors.white70),
              ),
            ],
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'breakfast', icon: Icon(Icons.wb_sunny_outlined), label: Text('בוקר')),
                ButtonSegment(value: 'dinner', icon: Icon(Icons.nightlight_outlined), label: Text('ערב')),
              ],
              selected: {_block},
              onSelectionChanged: (s) => setState(() => _block = s.first),
            ),
            const SizedBox(height: 12),
            _Summary(block: v, dinner: _block == 'dinner'),
            const SizedBox(height: 16),
            field('כמות אורחים', _guests, '${now(v.guests)} · מתמלא אוטומטית מהתוכניות; כאן רק לתיקון'),
            field('שעות עבודה', _hours, now(v.hours)),
            if (_block == 'dinner') field('עלות קייטרינג (₪)', _catering, now(v.catering, money: true)),
            const Text('תעודות משלוח – עלות מזון (₪)', style: TextStyle(fontWeight: FontWeight.w600)),
            Text(
              '${now(v.food, money: true)} · כל תעודה נוספת לטופס התעודות; מינוס = זיכוי',
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            for (final c in _notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: c,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]'))],
                        style: const TextStyle(fontSize: 18),
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          isDense: true,
                          hintText: 'סכום התעודה',
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'מחיקה',
                      onPressed: () => setState(() {
                        _notes.remove(c);
                        if (_notes.isEmpty) _notes.add(TextEditingController());
                      }),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => setState(() => _notes.add(TextEditingController())),
                icon: const Icon(Icons.add),
                label: const Text('תעודה נוספת'),
              ),
            ),
            if (pend.isNotEmpty) _EditList('ממתינים להרצה הבאה', pend, onCancel: _busy ? null : _cancel),
            if (done.isNotEmpty) _EditList('עודכנו לאחרונה', done),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('שמירה', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EditList extends StatelessWidget {
  final String title;
  final List<Edit> items;
  final void Function(Edit)? onCancel;
  const _EditList(this.title, this.items, {this.onCancel});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            for (final e in items)
              Row(
                children: [
                  Expanded(child: Text('${kField[e.field] ?? e.field}: ${valueText(e)}')),
                  if (e.pending && onCancel != null)
                    TextButton(
                      onPressed: () => onCancel!(e),
                      child: Text('ביטול', style: TextStyle(color: cs.error)),
                    )
                  else if (!e.pending)
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        e.status + (e.note.isEmpty ? '' : ' – ${e.note}'),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: e.status == 'עודכן' ? const Color(0xFF2F6B3A) : cs.error,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  final Block block;
  final bool dinner;
  const _Summary({required this.block, required this.dinner});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final g = block.guests ?? 0, t = block.total;
    Widget cell(String k, String v) => Expanded(
      child: Column(
        children: [
          Text(
            v,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          Text(k, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: (dinner ? kDinner : kBreakfast).withValues(alpha: .08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          cell('אורחים', fmtN(block.guests)),
          cell('עלות כוללת', fmtMoney(t)),
          cell('עלות לאורח', t != null && g > 0 ? '₪${(t / g).toStringAsFixed(2)}' : '—'),
        ],
      ),
    );
  }
}
