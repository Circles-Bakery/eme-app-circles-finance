/// Non-web fallback for the tax regime store (in-memory, per run).
String _regime = 'simplificado';

/// Returns the saved SAT regime, defaulting to 'simplificado'.
String loadTaxRegime() => _regime;

/// Persists the chosen SAT registration regime for this run only.
void saveTaxRegime(String regime) =>
    _regime = regime == 'trimestral' ? 'trimestral' : 'simplificado';
