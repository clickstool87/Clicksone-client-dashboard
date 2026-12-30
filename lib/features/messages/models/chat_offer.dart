import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../payments/money.dart';

/// Where a custom offer stands.
enum OfferStatus {
  pending('pending', 'Waiting for the client', Color(0xFFFFA62B)),
  accepted('accepted', 'Accepted', Color(0xFF37B980)),
  declined('declined', 'Declined', Color(0xFFD64545)),
  withdrawn('withdrawn', 'Withdrawn', Color(0xFF9A93AE)),
  expired('expired', 'Expired', Color(0xFF9A93AE));

  const OfferStatus(this.value, this.label, this.color);

  final String value;
  final String label;
  final Color color;

  static OfferStatus fromValue(Object? value) => OfferStatus.values.firstWhere(
    (status) => status.value == value,
    orElse: () => OfferStatus.pending,
  );
}

/// Choices the team can tick for what an offer includes.
const offerIncludeChoices = [
  'Source file',
  'High-resolution files',
  'Commercial use',
  'Print-ready files',
  'Social media sizes',
];

/// How long an offer can stay open, in days.
const offerExpiryChoices = [1, 2, 3, 5, 7, 14];

/// A custom offer the ClicksOne Team sends a client in chat
/// (`offers/{id}` in Firestore; the chat message points to it).
class ChatOffer {
  const ChatOffer({
    required this.id,
    required this.userId,
    required this.conversationId,
    required this.serviceId,
    required this.serviceTitle,
    required this.description,
    required this.price,
    required this.deliveryDays,
    required this.status,
    required this.createdAt,
    this.specialistName = '',
    this.currency = 'USD',
    this.revisions = 0,
    this.includes = const [],
    this.askRequirements = false,
    this.expiresAt,
    this.respondedAt,
    this.teamSeen = true,
  });

  final String id;
  final String userId;
  final String conversationId;
  final String serviceId;
  final String serviceTitle;
  final String specialistName;
  final String description;

  /// Whole units of [currency], e.g. 150 for $150.
  final int price;
  final String currency;
  final int deliveryDays;
  final int revisions;
  final List<String> includes;

  /// The client is asked for project details after accepting.
  final bool askRequirements;
  final DateTime? expiresAt;
  final OfferStatus status;
  final DateTime createdAt;
  final DateTime? respondedAt;

  /// The team has seen the client's answer (for the dashboard's bell).
  final bool teamSeen;

  /// The status to show: a pending offer past its end date is expired.
  OfferStatus effectiveStatus([DateTime? now]) {
    final end = expiresAt;
    if (status == OfferStatus.pending &&
        end != null &&
        !(now ?? DateTime.now()).isBefore(end)) {
      return OfferStatus.expired;
    }
    return status;
  }

  bool canRespond([DateTime? now]) =>
      effectiveStatus(now) == OfferStatus.pending;

  bool get hasValidTerms =>
      price > 0 && RegExp(r'^[A-Z]{3}$').hasMatch(currency);

  String get priceLabel =>
      hasValidTerms ? formatMoney(price, currency) : 'Price unavailable';

  String get deliveryLabel =>
      '$deliveryDays ${deliveryDays == 1 ? 'day' : 'days'} delivery';

  String get revisionsLabel =>
      revisions == 1 ? '1 revision' : '$revisions revisions';

  /// The text the chat message carries, for chat lists and notifications.
  String get chatText => 'Custom offer: $serviceTitle ($priceLabel)';

  factory ChatOffer.fromMap(String id, Map<String, dynamic> data) => ChatOffer(
    id: id,
    userId: data['userId'] as String? ?? '',
    conversationId: data['conversationId'] as String? ?? '',
    serviceId: data['serviceId'] as String? ?? '',
    serviceTitle: data['serviceTitle'] as String? ?? 'Custom offer',
    specialistName: data['specialistName'] as String? ?? '',
    description: data['description'] as String? ?? '',
    price: wholeUnits(data['price']),
    currency: switch (data['currency']) {
      null => 'USD', // Existing offers from before currency was stored.
      final String code => code.trim().toUpperCase(),
      _ => '',
    },
    deliveryDays: (data['deliveryDays'] as num?)?.toInt() ?? 1,
    revisions: (data['revisions'] as num?)?.toInt() ?? 0,
    includes: [
      for (final item in (data['includes'] as List? ?? const []))
        if (item is String) item,
    ],
    askRequirements: data['askRequirements'] == true,
    expiresAt: _date(data['expiresAt']),
    status: OfferStatus.fromValue(data['status']),
    createdAt: _date(data['createdAt']) ?? DateTime.now(),
    respondedAt: _date(data['respondedAt']),
    teamSeen: data['teamSeen'] != false,
  );

  ChatOffer copyWith({OfferStatus? status, bool? teamSeen, DateTime? at}) =>
      ChatOffer(
        id: id,
        userId: userId,
        conversationId: conversationId,
        serviceId: serviceId,
        serviceTitle: serviceTitle,
        specialistName: specialistName,
        description: description,
        price: price,
        currency: currency,
        deliveryDays: deliveryDays,
        revisions: revisions,
        includes: includes,
        askRequirements: askRequirements,
        expiresAt: expiresAt,
        status: status ?? this.status,
        createdAt: createdAt,
        respondedAt: at ?? respondedAt,
        teamSeen: teamSeen ?? this.teamSeen,
      );

  static DateTime? _date(Object? value) => switch (value) {
    Timestamp() => value.toDate(),
    DateTime() => value,
    String() => DateTime.tryParse(value),
    _ => null,
  };
}

/// What the team fills in on the Create an offer form.
class OfferDraft {
  const OfferDraft({
    required this.serviceId,
    required this.serviceTitle,
    required this.description,
    required this.price,
    required this.deliveryDays,
    this.specialistName = '',
    this.revisions = 0,
    this.includes = const [],
    this.askRequirements = true,
    this.expiresInDays,
  });

  final String serviceId;
  final String serviceTitle;
  final String specialistName;
  final String description;
  final int price;
  final int deliveryDays;
  final int revisions;
  final List<String> includes;
  final bool askRequirements;

  /// Null: the offer does not expire.
  final int? expiresInDays;
}
