/// Web implementation of the token store, backed by localStorage.
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

const _kTokenKey = 'cb_loyverse_token';

/// Returns the saved Loyverse API token, or empty string if none.
String loadLoyverseToken() => html.window.localStorage[_kTokenKey] ?? '';

/// Saves the Loyverse API token in localStorage.
void saveLoyverseToken(String token) {
  html.window.localStorage[_kTokenKey] = token;
}
