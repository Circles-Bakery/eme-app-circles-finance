/// VM / non-web implementation of the token store (in-memory only).
library;

final Map<String, String> _mem = {};

/// Returns the saved Loyverse API token, or empty string if none.
String loadLoyverseToken() => _mem['loyverse'] ?? '';

/// Saves the Loyverse API token for this session.
void saveLoyverseToken(String token) => _mem['loyverse'] = token;
