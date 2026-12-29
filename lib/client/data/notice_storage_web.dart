import 'package:web/web.dart' as web;

String? readNoticeCutoff(String key) => web.window.localStorage.getItem(key);

void saveNoticeCutoff(String key, String value) =>
    web.window.localStorage.setItem(key, value);
