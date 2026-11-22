// כתובת ה-/exec של השרת בגוגל (Apps Script). אפשר גם בבנייה: --dart-define=API=https://script.google.com/macros/s/.../exec
const String kApiUrl = String.fromEnvironment('API', defaultValue: '');
