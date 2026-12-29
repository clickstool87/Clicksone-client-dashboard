// The dashboard runs on the web. Keep widget tests isolated from browser APIs.
final _values = <String, String>{};

String? readNoticeCutoff(String key) => _values[key];

void saveNoticeCutoff(String key, String value) => _values[key] = value;
