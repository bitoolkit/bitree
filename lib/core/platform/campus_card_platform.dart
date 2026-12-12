import 'dart:io';

import 'package:flutter/services.dart';

class CampusCardCapabilities {
  const CampusCardCapabilities({
    required this.supportsQuickEntries,
    required this.canPinShortcut,
    required this.canRequestTile,
  });

  static const unsupported = CampusCardCapabilities(
    supportsQuickEntries: false,
    canPinShortcut: false,
    canRequestTile: false,
  );

  final bool supportsQuickEntries;
  final bool canPinShortcut;
  final bool canRequestTile;
}

enum TileAddResult { added, alreadyAdded, dismissed, unsupported, failed }

/// Platform bridge for campus card launch intents, Android shortcuts, QS tile,
/// and temporary screen brightness boost.
class CampusCardPlatform {
  static const _channel = MethodChannel('dev.so1ve.bitree/campus_card');
  bool _watching = false;

  Future<bool> takePendingOpen() async {
    if (!Platform.isAndroid) return false;
    try {
      final target = await _channel.invokeMethod<String>('takeLaunchTarget');
      return target == 'campus_card';
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  void watchOpenRequests(VoidCallback onOpen) {
    if (!Platform.isAndroid) return;
    _watching = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'open') onOpen();
    });
  }

  Future<CampusCardCapabilities> capabilities() async {
    if (!Platform.isAndroid) return CampusCardCapabilities.unsupported;
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>(
        'getCapabilities',
      );
      return CampusCardCapabilities(
        supportsQuickEntries: true,
        canPinShortcut: raw?['canPinShortcut'] == true,
        canRequestTile: raw?['canRequestTile'] == true,
      );
    } on MissingPluginException {
      return CampusCardCapabilities.unsupported;
    } on PlatformException {
      return CampusCardCapabilities.unsupported;
    }
  }

  Future<bool> pinShortcut() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('pinShortcut') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<TileAddResult> requestAddTile() async {
    if (!Platform.isAndroid) return TileAddResult.unsupported;
    try {
      final status = await _channel.invokeMethod<String>('requestAddTile');
      return switch (status) {
        'added' => TileAddResult.added,
        'alreadyAdded' => TileAddResult.alreadyAdded,
        'dismissed' => TileAddResult.dismissed,
        'unsupported' => TileAddResult.unsupported,
        _ => TileAddResult.failed,
      };
    } on MissingPluginException {
      return TileAddResult.unsupported;
    } on PlatformException {
      return TileAddResult.failed;
    }
  }

  Future<void> setMaxBrightness(bool enabled) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('setMaxBrightness', enabled);
    } on MissingPluginException {
      // Ignore on unsupported platforms or tests.
    } on PlatformException {
      // Brightness boost is best-effort.
    }
  }

  void dispose() {
    if (_watching) _channel.setMethodCallHandler(null);
  }
}
