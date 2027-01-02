import 'dart:async';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/foundation.dart';

import '../../../client/data/client_repository.dart';
import '../models/business_card.dart';

/// Biggest profile picture that is kept (the database rules say the same).
const maxProfilePhotoBytes = 700 * 1024;

/// The client's business card and profile picture, live: a change made in
/// the mobile app shows here at once, and the other way round.
class ProfileCardController extends ChangeNotifier {
  ProfileCardController(this._repository) {
    load();
  }

  final ClientRepository _repository;
  StreamSubscription<BusinessCard?>? _cards;
  StreamSubscription<Uint8List?>? _photos;

  BusinessCard _card = const BusinessCard();
  Uint8List? _photo;
  bool _ready = false;
  bool _failed = false;

  BusinessCard get card => _card;
  Uint8List? get photo => _photo;

  /// The saved card is known. Until then it must not be edited: saving would
  /// replace a card the client made earlier.
  bool get ready => _ready;

  /// The card could not be loaded; [load] tries again.
  bool get failed => _failed && !_ready;

  void load() {
    _cards?.cancel();
    _photos?.cancel();
    _failed = false;
    _cards = _repository.businessCard().listen((card) {
      _card = card ?? const BusinessCard();
      _ready = true;
      notifyListeners();
    }, onError: _cardError);
    _photos = _repository.profilePhoto().listen(
      (photo) {
        // Only a new picture is drawn again.
        if (listEquals(photo, _photo)) return;
        _photo = photo;
        notifyListeners();
      },
      // The initials show instead.
      onError: (Object _) {},
    );
  }

  void _cardError(Object error) {
    // Without access nothing can be stored there yet, so there is no older
    // card to lose.
    if (error is FirebaseException && error.code == 'permission-denied') {
      _ready = true;
    } else {
      _failed = true;
    }
    notifyListeners();
  }

  /// Throws when the card could not be saved.
  Future<void> saveCard(BusinessCard card) async {
    await _repository.saveBusinessCard(card);
    _card = card;
    notifyListeners();
  }

  /// Null removes the picture. Throws when that did not work.
  Future<void> savePhoto(Uint8List? photo) async {
    await _repository.saveProfilePhoto(photo);
    _photo = photo;
    notifyListeners();
  }

  @override
  void dispose() {
    _cards?.cancel();
    _photos?.cancel();
    super.dispose();
  }

  @override
  void notifyListeners() {
    // A save can finish after the client has logged out.
    if (hasListeners) super.notifyListeners();
  }
}
