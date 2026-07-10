// ============================================================
// WIRE ECHO — parsed gate response
// ============================================================
// Wraps the flat contract of the config endpoint:
//
//   { "ok": true,  "url": "https://…", "expires": 1712345678 }
//   { "ok": false, "message": "No data" }
//
// Value-only (no I/O) — safe to log verbatim in debug mode and to
// pass across isolates. Persistence happens in CoalWire AFTER
// constructing the echo.
// ============================================================

class WireEcho {
  const WireEcho._({
    required this.ok,
    this.portalUrl,
    this.expiresAt,
    this.note,
  });

  final bool ok;
  final String? portalUrl;
  final int? expiresAt;
  final String? note;

  bool get hasPortal => portalUrl != null && portalUrl!.isNotEmpty;

  factory WireEcho.granted(String url, int? expires) => WireEcho._(
        ok: true,
        portalUrl: url,
        expiresAt: expires,
      );

  factory WireEcho.denied(String? reason) => WireEcho._(
        ok: false,
        note: reason,
      );

  factory WireEcho.fromMap(Map<String, dynamic> map) {
    final bool ok = map['ok'] == true;
    if (!ok) {
      return WireEcho.denied(map['message']?.toString());
    }
    final String? url = map['url']?.toString();
    if (url == null || url.isEmpty) {
      return WireEcho.denied('no-url');
    }
    final dynamic exp = map['expires'];
    final int? expiresAt = exp is int
        ? exp
        : (exp is String ? int.tryParse(exp) : null);
    return WireEcho.granted(url, expiresAt);
  }
}
