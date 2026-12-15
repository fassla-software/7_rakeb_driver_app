import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

/// Decides whether the "connection to API server failed because of the
/// internet" message should really be shown.
///
/// A request can fail while the phone is online (a slow server, a timeout on
/// a background refresh). Showing "no internet" then is wrong, so the message
/// is shown only when the phone has no network at all, and at most once every
/// 15 seconds so background refreshes don't stack it.
class NetworkErrorGate {
  static const String _key = 'connection_to_api_server_failed';
  static DateTime? _lastShown;
  static bool _checking = false;

  static bool isNetworkMessage(String message) =>
      message == _key || message == _key.tr;

  static Future<void> showIfOffline(VoidCallback show) async {
    if (_checking) return;
    _checking = true;
    try {
      final List<ConnectivityResult> results =
          await Connectivity().checkConnectivity();
      final bool offline = results.isEmpty ||
          results.every((ConnectivityResult r) => r == ConnectivityResult.none);
      if (!offline) {
        if (kDebugMode) {
          print('====> Network message hidden: the phone is online');
        }
        return;
      }
      final DateTime now = DateTime.now();
      if (_lastShown != null &&
          now.difference(_lastShown!) < const Duration(seconds: 15)) {
        return;
      }
      _lastShown = now;
      show();
    } catch (_) {
      // If connectivity can't be read, don't show a possibly wrong message.
    } finally {
      _checking = false;
    }
  }
}
