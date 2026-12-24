/// Emoji reactions on chat messages, shared by the app and the CSR
/// dashboard. Each person has at most one reaction per message, stored on
/// the message as `reactions: {uid: emoji}`.
library;

/// The reactions people can choose: a short, professional set.
const reactionChoices = ['👍', '✅', '❌', '😊', '🙏', '👏'];

/// Chats where messages can get reactions.
abstract interface class ReactsToMessages {
  /// Sets this person's reaction on a message; null removes it.
  Future<void> react(String conversationId, String messageId, String? emoji);
}

/// The `reactions` field of a message, keeping only known emoji.
Map<String, String> reactionsFrom(Object? value) {
  if (value is! Map) return const {};
  return {
    for (final entry in value.entries)
      if (entry.key is String && reactionChoices.contains(entry.value))
        entry.key as String: entry.value as String,
  };
}

/// What tapping [emoji] does when [current] is already chosen: the same
/// one again removes it (as in WhatsApp), another one replaces it.
String? nextReaction(String? current, String emoji) =>
    current == emoji ? null : emoji;
