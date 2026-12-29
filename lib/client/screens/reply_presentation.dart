import 'package:flutter/material.dart' show StringCharacters;

import '../data/client_models.dart';

/// The CSR dashboard sends legacy replies as a one-line quote followed by
/// a newline and the answer. The legacy format carries no message ID.
class LegacyTeamReply {
  const LegacyTeamReply(this.quotedText, this.body);

  final String quotedText;
  final String body;

  static final _prefix = RegExp(r'^↪ “([^\r\n]{1,400})”\r?\n');

  static LegacyTeamReply? fromMessage(ClientMessage message) {
    if (!message.fromTeam ||
        message.system ||
        message.deleted ||
        message.offerId != null ||
        message.attachment != null ||
        message.replyTo != null) {
      return null;
    }
    final prefix = _prefix.firstMatch(message.text);
    if (prefix == null) return null;
    final body = message.text.substring(prefix.end);
    final quote = prefix.group(1)!;
    if (body.trim().isEmpty ||
        quote.trim() != quote ||
        quote.characters.length > 100 ||
        RegExp(r'\s{2,}').hasMatch(quote)) {
      return null;
    }
    return LegacyTeamReply(quote, body);
  }

  String? senderFrom(Iterable<ClientMessage> earlierMessages) {
    bool? isTeam;
    for (final message in earlierMessages) {
      if (!message.canReply ||
          message.text
                  .replaceAll(RegExp(r'\s+'), ' ')
                  .trim()
                  .characters
                  .take(100)
                  .toString() !=
              quotedText) {
        continue;
      }
      if (isTeam != null && isTeam != message.fromTeam) return null;
      isTeam = message.fromTeam;
    }
    return switch (isTeam) {
      true => teamName,
      false => 'You',
      null => null,
    };
  }
}
