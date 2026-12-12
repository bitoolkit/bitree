import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'errors.dart';

const _secureStorage = FlutterSecureStorage(
  aOptions: AndroidOptions(resetOnError: false),
  iOptions: IOSOptions(
    accessibility: KeychainAccessibility.unlocked_this_device,
  ),
  mOptions: MacOsOptions(
    accessibility: KeychainAccessibility.unlocked_this_device,
    // Match SchoolStorage: ad-hoc macOS builds use the login keychain.
    usesDataProtectionKeychain: false,
  ),
);

const _openIdKey = 'bitree.campus_card.openid';

class CampusCardStorage {
  Future<String?> readOpenId() =>
      _access(() => _secureStorage.read(key: _openIdKey));

  Future<void> saveOpenId(String openId) =>
      _access(() => _secureStorage.write(key: _openIdKey, value: openId));

  Future<void> clear() => _access(() => _secureStorage.delete(key: _openIdKey));

  Future<T> _access<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on Exception catch (error) {
      throw CampusCardFailure(
        CampusCardIssue.storageUnavailable,
        detail: error.toString(),
      );
    }
  }
}
