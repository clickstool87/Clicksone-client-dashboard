// Non-web builds have no browser audio. Keep the bell functional.
class ClientChime {
  void listen() {}
  void play() {}
  void dispose() {}
}
