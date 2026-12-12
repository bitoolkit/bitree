import 'package:flutter/foundation.dart';

import 'client.dart';
import 'errors.dart';
import 'model.dart';
import 'storage.dart';

class CampusCardController extends ChangeNotifier {
  CampusCardController({CampusCardStorage? storage, CampusCardClient? client})
    : _storage = storage ?? CampusCardStorage(),
      _client = client ?? CampusCardClient();

  final CampusCardStorage _storage;
  final CampusCardClient _client;

  Future<void>? _loadFuture;
  String? _openId;
  CampusCardCode? _code;
  CampusCardFailure? _error;
  bool _loaded = false;
  bool _loading = false;
  bool _disposed = false;
  int _requestId = 0;

  bool get loaded => _loaded;
  bool get hasLink => _openId != null && _openId!.isNotEmpty;
  bool get loading => _loading;
  CampusCardCode? get code => _code;
  CampusCardFailure? get error => _error;

  Future<void> load() => _loadFuture ??= _load();

  Future<void> _load() async {
    try {
      final saved = await _storage.readOpenId();
      if (_disposed) return;
      _openId = saved != null && saved.isNotEmpty ? saved : null;
      _error = null;
    } on CampusCardFailure catch (error) {
      if (_disposed) return;
      _error = error;
    } finally {
      if (!_disposed) {
        _loaded = true;
        notifyListeners();
      }
    }
  }

  Future<void> refresh() async {
    await load();
    if (_disposed) return;
    final openId = _openId;
    if (openId == null || openId.isEmpty) return;

    final requestId = ++_requestId;
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final code = await _client.fetch(openId);
      if (_disposed || requestId != _requestId) return;
      _code = code;
      _error = null;
    } on CampusCardFailure catch (error) {
      if (_disposed || requestId != _requestId) return;
      _error = error;
    } finally {
      if (!_disposed && requestId == _requestId) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// Validates the pasted link or token by fetching a live code, then saves it.
  Future<void> saveLink(String rawInput) async {
    final openId = extractCampusCardOpenId(rawInput);
    if (openId == null) {
      throw const CampusCardFailure(CampusCardIssue.invalidLink);
    }

    final code = await _client.fetch(openId);
    if (_disposed) return;
    await _storage.saveOpenId(openId);
    if (_disposed) return;

    _requestId++;
    _openId = openId;
    _code = code;
    _error = null;
    _loaded = true;
    _loading = false;
    notifyListeners();
  }

  Future<void> clearLink() async {
    _requestId++;
    await _storage.clear();
    if (_disposed) return;
    _openId = null;
    _code = null;
    _error = null;
    _loaded = true;
    _loading = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
