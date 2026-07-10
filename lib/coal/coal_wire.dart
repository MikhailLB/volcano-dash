import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../forge/forge_dial.dart';
import '../mold/mold_reply.dart';
import 'coal_husk.dart';
import 'coal_tap.dart';
import 'coal_vault.dart';

// ============================================================
// COAL WIRE — POSTs the merged attribution to the config gate
// ============================================================
// Builds a single flat JSON per §"Config Request Contract" §2 and
// POSTs it with the forged UA. Returns a WireEcho verdict. On
// grant persists the portal URL + TTL to the vault so subsequent
// boots can bypass the full pipeline.
//
// Some backends intentionally return non-200 status codes with a
// valid contract body (e.g. `HTTP 404 + {"ok":false}`) as an
// anti-scanner measure. We parse the body first; if it decodes to
// a map with an `ok` field we trust it regardless of HTTP status.
// ============================================================

class CoalWire {
  CoalWire(this._vault);

  final CoalVault _vault;

  Future<WireEcho> query({
    required CoalTap tap,
    required String? pushToken,
  }) async {
    final String endpoint = ForgeDial.wireHatch;
    if (endpoint.isEmpty) {
      return WireEcho.denied('no-endpoint');
    }

    final Map<String, dynamic> body = <String, dynamic>{};
    body.addAll(tap.mergedBody());

    body['af_id'] = await tap.uid() ?? '';
    body['bundle_id'] = ForgeDial.packageId;
    body['os'] = 'Android';
    body['store_id'] = ForgeDial.marketId;
    body['locale'] = _rfcLocale();
    if (pushToken != null && pushToken.isNotEmpty) {
      body['push_token'] = pushToken;
      // Only pair token with project id — never send one without
      // the other (contract §5).
      body['firebase_project_id'] = ForgeDial.bellProject;
    }

    if (kDebugMode) {
      debugPrint('[CoalWire] POST $endpoint');
      debugPrint('[CoalWire] request body: ${jsonEncode(body)}');
      debugPrint('[CoalWire] request UA: ${pitHttp.userAgent}');
    }

    try {
      final dynamic reply = await pitHttp
          .post(
            Uri.parse(endpoint),
            headers: const <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));

      if (kDebugMode) {
        debugPrint('[CoalWire] response ${reply.statusCode}: ${reply.body}');
      }

      Map<String, dynamic>? map;
      try {
        final dynamic decoded = jsonDecode(reply.body);
        if (decoded is Map && decoded.containsKey('ok')) {
          map = decoded.map<String, dynamic>(
            (dynamic k, dynamic v) =>
                MapEntry<String, dynamic>(k.toString(), v),
          );
        }
      } catch (_) {}

      if (map == null) {
        return WireEcho.denied('http-${reply.statusCode}');
      }

      final WireEcho echo = WireEcho.fromMap(map);
      if (kDebugMode) {
        debugPrint('[CoalWire] parsed echo: ok=${echo.ok} '
            'portal=${echo.portalUrl} ttl=${echo.expiresAt} '
            'note=${echo.note}');
      }

      if (echo.ok && echo.hasPortal) {
        await _vault.writePortal(echo.portalUrl!);
        if (echo.expiresAt != null) {
          await _vault.writePortalTtl(echo.expiresAt!);
        }
      }
      return echo;
    } on TimeoutException {
      return WireEcho.denied('timeout');
    } on SocketException {
      return WireEcho.denied('socket');
    } catch (e) {
      return WireEcho.denied('exception:${e.runtimeType}');
    }
  }

  static String _rfcLocale() {
    final String raw = Platform.localeName;
    if (raw.isEmpty) return 'en';
    final int cut = raw.indexOf('@');
    return cut < 0 ? raw : raw.substring(0, cut);
  }
}
