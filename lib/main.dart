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

String valueText(Edit e) => e.value is List
    ? (e.value as List).map((x) => '₪${fmtExact(numOf(x))}').join(' + ')
    : fmtExact(numOf(e.value));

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

// ---------------------------------------------------------------- מסך חודש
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
  final _todayKey = GlobalKey();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _refresh(scroll: true);
  }

  Future<void> _refresh({bool scroll = false}) async {
    setState(() => _loading = true);
    try {
      final j = await api.call('month', {'ym': _ym});
      setState(() => _data = MonthData.fromJson(j));
      if (scroll) {
        Future.delayed(const Duration(milliseconds: 300), _scrollToToday);
      }
    } on ApiError catch (e) {
      if (e.code == 'bad_password') return widget.onLogout();
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _scrollToToday() {
    final box = _todayKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !_scroll.hasClients || !box.attached) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final target = (_scroll.offset + top - kToolbarHeight - 90).clamp(0.0, _scroll.position.maxScrollExtent);
    _scroll.jumpTo(target);
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final cs = Theme.of(context).colorScheme;
    final upd = d == null || d.updated.isEmpty ? null : DateTime.tryParse(d.updated)?.toLocal();
    final months = {...?d?.months, _ym}.toList()..sort();
    final y = int.parse(_ym.substring(0, 4)), m = int.parse(_ym.substring(5));
    final n = DateTime(y, m + 1, 0).day, today = iso(DateTime.now());
    double tb = 0, td = 0, cb = 0, cd = 0;
    if (d != null) {
      for (final day in d.days.values) {
        final b = day['breakfast']!, dn = day['dinner']!;
        if (b.counted) {
          tb += b.guests ?? 0;
          cb += b.total ?? 0;
        }
        if (dn.counted) {
          td += dn.guests ?? 0;
          cd += dn.total ?? 0;
        }
      }
    }
    final pend = d?.edits.where((e) => e.pending).length ?? 0;
    String per(double c, double g) => g > 0 ? '₪${(c / g).toStringAsFixed(2)}' : '—';
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('טבלת עלויות', style: TextStyle(fontWeight: FontWeight.w700)),
            Text(
              upd == null
                  ? 'עוד לא התקבלו נתונים מהמחשב'
                  : 'עודכן מהמחשב: ${upd.day}/${upd.month} ${upd.hour.toString().padLeft(2, '0')}:${upd.minute.toString().padLeft(2, '0')}',
              style: const TextStyle(fontSize: 12.5, color: Colors.white70),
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
        child: SingleChildScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final mm in months)
                    ChoiceChip(
                      label: Text('${kMonths[int.parse(mm.substring(5)) - 1]} ${mm.substring(0, 4)}'),
                      selected: mm == _ym,
                      onSelected: (_) {
                        setState(() {
                          _ym = mm;
                          _data = null;
                        });
                        _refresh(scroll: true);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _Tile('סועדי בוקר (נספרים)', fmtN(tb), 'עלות לאורח ${per(cb, tb)}', kBreakfast)),
                  const SizedBox(width: 10),
                  Expanded(child: _Tile('סועדי ערב (נספרים)', fmtN(td), 'עלות לאורח ${per(cd, td)}', kDinner)),
                ],
              ),
              if (pend > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    '$pend שינויים ממתינים - ייכנסו לטבלה בהרצה הבאה (${nextRun()})',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                ),
              const SizedBox(height: 10),
              if (d != null)
                for (var k = 1; k <= n; k++)
                  _DayCard(
                    key: iso(DateTime(y, m, k)) == today ? _todayKey : null,
                    date: DateTime(y, m, k),
                    data: d,
                    today: today,
                    onTap: () async {
                      final changed = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => DayScreen(date: DateTime(y, m, k), data: d),
                        ),
                      );
                      if (changed == true) _refresh();
                    },
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final String k, v, s;
  final Color c;
  const _Tile(this.k, this.v, this.s, this.c);
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 4, color: c),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(k, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                Text(
                  v,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Text(s, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DayCard extends StatelessWidget {
  final DateTime date;
  final MonthData data;
  final String today;
  final VoidCallback onTap;
  const _DayCard({super.key, required this.date, required this.data, required this.today, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final key = iso(date), cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final b = data.block(key, 'breakfast'), dn = data.block(key, 'dinner');
    final past = key.compareTo(today) <= 0;
    final pend = data.pendingOf(key).length;
    Widget val(double? v, String what, {bool money = false, bool need = false}) {
      if (need && past && v == null) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          decoration: BoxDecoration(color: kWarn, borderRadius: BorderRadius.circular(6)),
          child: Text('חסר $what', style: const TextStyle(color: kWarnInk)),
        );
      }
      return Text(money ? fmtMoney(v) : fmtN(v), style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]));
    }

    Widget dot(String t) => Text(t, style: TextStyle(color: cs.onSurfaceVariant));
    Widget line(String tag, Color c, List<Widget> items) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 44,
            child: Text(
              tag,
              style: TextStyle(fontWeight: FontWeight.w600, color: dark && c == kDinner ? const Color(0xFF9FB1D8) : c),
            ),
          ),
          Expanded(
            child: Wrap(spacing: 5, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: items),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: cs.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: key == today ? kGold : cs.outlineVariant, width: key == today ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'יום ${kDays[date.weekday % 7]} ${date.day}/${date.month}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (pend > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: kWarn, borderRadius: BorderRadius.circular(99)),
                        child: Text('$pend ממתינים', style: const TextStyle(fontSize: 12, color: kWarnInk)),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                line('בוקר', kBreakfast, [
                  val(b.guests, 'אורחים'),
                  dot('אורחים ·'),
                  val(b.hours, 'שעות', need: true),
                  dot('שעות · מזון'),
                  val(b.food, 'מזון', money: true, need: true),
                ]),
                line('ערב', kDinner, [
                  val(dn.guests, 'אורחים'),
                  dot('אורחים ·'),
                  val(dn.hours, 'שעות', need: true),
                  dot('שעות · קייטרינג'),
                  val(dn.catering, 'קייטרינג', money: true),
                  dot('· מזון'),
                  val(dn.food, 'מזון', money: true, need: true),
                ]),
              ],
            ),
          ),
        ),
      ),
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
