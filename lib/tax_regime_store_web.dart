// Web implementation of the tax regime store, backed by localStorage.
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

const _kRegimeKey = 'cb_tax_regime';

/// Returns the saved SAT regime ('simplificado' | 'trimestral'), or
/// 'simplificado' when none was saved before.
String loadTaxRegime() {
  final v = html.window.localStorage[_kRegimeKey];
  return (v == 'trimestral') ? 'trimestral' : 'simplificado';
}

/// Persists the chosen SAT registration regime on this device.
void saveTaxRegime(String regime) {
  html.window.localStorage[_kRegimeKey] =
      regime == 'trimestral' ? 'trimestral' : 'simplificado';
}
