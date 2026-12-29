import 'package:web/web.dart' as web;

const _key = 'clicksone-client-theme';

bool readDarkTheme() {
  try {
    return web.window.localStorage.getItem(_key) == 'dark';
  } on Object {
    return false;
  }
}

void saveDarkTheme(bool dark) {
  final theme = dark ? 'dark' : 'light';
  web.document.documentElement?.setAttribute('data-client-theme', theme);
  try {
    web.window.localStorage.setItem(_key, theme);
  } on Object {
    // The app can keep the selected theme for this session without storage.
  }
}
