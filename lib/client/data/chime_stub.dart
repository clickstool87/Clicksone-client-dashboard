// Non-web builds have no browser audio. Keep the bell functional.
class ClientChime {
  ClientChime(String uid);
  bool get enabled => false;
  bool get ready => false;
  void onGesture(void Function(double, double) callback) {}
  void stopListening() {}
  Future<bool> enable() async => false;
  void mute() {}
  void play() {}
  void dispose() {}
}
