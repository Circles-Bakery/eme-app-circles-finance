// Platform-conditional persistence for the SAT registration regime shown on
// the dashboard taxes card. Usage: `import 'tax_regime_store.dart';` then
// call [loadTaxRegime] / [saveTaxRegime].
export 'tax_regime_store_stub.dart'
    if (dart.library.html) 'tax_regime_store_web.dart';
