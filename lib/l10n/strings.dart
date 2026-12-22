/// Bilingual UI strings. Spanish is the default; English is the toggle.
/// Keys are stable; values are plain language (no jargon).

class L {
  static const String es = 'es';
  static const String en = 'en';

  static String lang = es;

  static final Map<String, Map<String, String>> _t = {
    // ---- app / nav
    'appTitle': {'es': 'Circles Bakery', 'en': 'Circles Bakery'},
    'navExpenses': {'es': 'Gastos', 'en': 'Expenses'},
    'navDashboard': {'es': 'Panel', 'en': 'Dashboard'},
    'navLosses': {'es': 'Mermas', 'en': 'Losses'},
    'navReview': {'es': 'Revisión', 'en': 'Review'},
    'navSettings': {'es': 'Ajustes', 'en': 'Settings'},
    'language': {'es': 'Idioma', 'en': 'Language'},

    // ---- login
    'loginTitle': {'es': 'Iniciar sesión', 'en': 'Sign in'},
    'loginHint': {
      'es': 'Te enviamos un código de 6 dígitos a tu correo.',
      'en': 'We email you a 6-digit code.',
    },
    'username': {'es': 'Usuario', 'en': 'Username'},
    'email': {'es': 'Correo electrónico', 'en': 'Email'},
    'noAccount': {'es': 'No hay una cuenta con este correo.', 'en': 'No account found for this email.'},
    'sendCode': {'es': 'Enviar código', 'en': 'Send code'},
    'codeSent': {'es': 'Código enviado. Revisa tu correo.', 'en': 'Code sent. Check your email.'},
    'code': {'es': 'Código', 'en': 'Code'},
    'signIn': {'es': 'Entrar', 'en': 'Sign in'},
    'logout': {'es': 'Cerrar sesión', 'en': 'Sign out'},
    'loginError': {'es': 'No pudimos entrar. Revisa el código.', 'en': 'Could not sign in. Check the code.'},

    // ---- expense form
    'newExpense': {'es': 'Nuevo gasto', 'en': 'New expense'},
    'editExpense': {'es': 'Editar gasto', 'en': 'Edit expense'},
    'date': {'es': 'Fecha', 'en': 'Date'},
    'location': {'es': 'Sucursal', 'en': 'Location'},
    'amount': {'es': 'Monto', 'en': 'Amount'},
    'currency': {'es': 'Moneda', 'en': 'Currency'},
    'category': {'es': 'Categoría', 'en': 'Category'},
    'vendor': {'es': 'Proveedor', 'en': 'Vendor'},
    'vendorHint': {'es': 'Escribe o elige uno', 'en': 'Type or pick one'},
    'paymentMethod': {'es': 'Método de pago', 'en': 'Payment method'},
    'paidBy': {'es': 'Pagado por', 'en': 'Paid by'},
    'receipt': {'es': 'Foto de recibo', 'en': 'Receipt photo'},
    'takePhoto': {'es': 'Tomar foto', 'en': 'Take photo'},
    'chooseFile': {'es': 'Elegir archivo', 'en': 'Choose file'},
    'hasInvoice': {'es': 'Tiene factura', 'en': 'Has invoice (factura)'},
    'notes': {'es': 'Notas', 'en': 'Notes'},
    'quantity': {'es': 'Cantidad', 'en': 'Quantity'},
    'unit': {'es': 'Unidad', 'en': 'Unit'},
    'save': {'es': 'Guardar', 'en': 'Save'},
    'cancel': {'es': 'Cancelar', 'en': 'Cancel'},
    'delete': {'es': 'Eliminar', 'en': 'Delete'},
    'edit': {'es': 'Editar', 'en': 'Edit'},
    'duplicate': {'es': 'Duplicar', 'en': 'Duplicate'},
    'duplicateLast': {'es': 'Duplicar el último', 'en': 'Duplicate last'},
    'required': {'es': 'Campo obligatorio', 'en': 'Required'},
    'amountRequired': {'es': 'Escribe el monto.', 'en': 'Enter the amount.'},
    'categoryRequired': {'es': 'Elige una categoría.', 'en': 'Pick a category.'},
    'saved': {'es': 'Gasto guardado.', 'en': 'Expense saved.'},
    'deleted': {'es': 'Gasto eliminado.', 'en': 'Expense deleted.'},
    'pettyCashFlag': {
      'es': 'Efectivo chicos: requiere revisión del gerente.',
      'en': 'Petty cash: needs manager review.',
    },
    'recentExpenses': {'es': 'Gastos recientes', 'en': 'Recent expenses'},
    'noExpenses': {'es': 'Aún no hay gastos.', 'en': 'No expenses yet.'},
    'needsReview': {'es': 'Requiere revisión', 'en': 'Needs review'},
    'reviewed': {'es': 'Revisado', 'en': 'Reviewed'},
    'noReceipt': {'es': 'Sin recibo', 'en': 'No receipt'},

    // ---- losses
    'newLoss': {'es': 'Nueva merma', 'en': 'New loss'},
    'product': {'es': 'Producto', 'en': 'Product'},
    'reason': {'es': 'Causa', 'en': 'Reason'},
    'estimatedValue': {'es': 'Valor estimado', 'en': 'Estimated value'},
    'recentLosses': {'es': 'Mermas recientes', 'en': 'Recent losses'},
    'noLosses': {'es': 'Aún no hay mermas.', 'en': 'No losses yet.'},
    'savedLoss': {'es': 'Merma guardada.', 'en': 'Loss saved.'},

    // ---- dashboard
    'dashboard': {'es': 'Panel', 'en': 'Dashboard'},
    'dateRange': {'es': 'Periodo', 'en': 'Date range'},
    'today': {'es': 'Hoy', 'en': 'Today'},
    'last7': {'es': '7 días', 'en': '7 days'},
    'last30': {'es': '30 días', 'en': '30 days'},
    'custom': {'es': 'Personalizado', 'en': 'Custom'},
    'allLocations': {'es': 'Todas', 'en': 'All'},
    'revenue': {'es': 'Ventas', 'en': 'Revenue'},
    'expenses': {'es': 'Gastos', 'en': 'Expenses'},
    'net': {'es': 'Ganancia neta', 'en': 'Net profit'},
    'vsPrev': {'es': 'vs periodo anterior', 'en': 'vs previous period'},
    'byCategory': {'es': 'Gastos por categoría', 'en': 'Expenses by category'},
    'topVendors': {'es': 'Top proveedores', 'en': 'Top vendors'},
    'revenueVsExpenses': {'es': 'Ventas vs gastos', 'en': 'Revenue vs expenses'},
    'byLocation': {'es': 'Por sucursal', 'en': 'By location'},
    'lossesByReason': {'es': 'Mermas por causa', 'en': 'Losses by reason'},
    'inventory': {'es': 'Inventario', 'en': 'Inventory'},
    'lowStock': {'es': 'Stock bajo', 'en': 'Low stock'},
    'navInventory': {'es': 'Inventario', 'en': 'Inventory'},
    'addItem': {'es': 'Agregar artículo', 'en': 'Add item'},
    'editItem': {'es': 'Editar artículo', 'en': 'Edit item'},
    'itemName': {'es': 'Artículo', 'en': 'Item'},
    'currentStock': {'es': 'Stock actual', 'en': 'Current stock'},
    'lowStockThreshold': {'es': 'Umbral de stock bajo', 'en': 'Low-stock threshold'},
    'unitCost': {'es': 'Costo unitario', 'en': 'Unit cost'},
    'recordMove': {'es': 'Registrar movimiento', 'en': 'Record movement'},
    'moveType': {'es': 'Tipo de movimiento', 'en': 'Movement type'},
    'quantityChange': {'es': 'Cantidad', 'en': 'Quantity'},
    'quantityHelp': {
      'es': 'Positivo = entrada · negativo = salida',
      'en': 'Positive = stock in · negative = stock out',
    },
    'itemDeleted': {'es': 'Artículo borrado.', 'en': 'Item deleted.'},
    'deleteItemQ': {'es': '¿Borrar este artículo?', 'en': 'Delete this item?'},
    'noItems': {
      'es': 'Sin artículos todavía. Toca + para agregar el primero.',
      'en': 'No items yet. Tap + to add the first one.',
    },
    'recentMoves': {'es': 'Movimientos recientes', 'en': 'Recent movements'},
    'unknownItem': {'es': '(artículo borrado)', 'en': '(item deleted)'},
    'forecast': {'es': 'Proyección', 'en': 'Forecast'},
    'forecastNote': {
      'es': 'Estimación con el ritmo actual. No es asesoría fiscal.',
      'en': 'Estimate from current run-rate. Not tax advice.',
    },
    'in30': {'es': '30 días', 'en': '30 days'},
    'in60': {'es': '60 días', 'en': '60 days'},
    'in90': {'es': '90 días', 'en': '90 days'},
    'projectedRevenue': {'es': 'Ventas', 'en': 'Revenue'},
    'projectedExpenses': {'es': 'Gastos', 'en': 'Expenses'},
    'projectedCash': {'es': 'Efectivo neto', 'en': 'Net cash'},
    'estTax': {'es': 'IVA estimado (12%)', 'en': 'Est. tax (12% VAT)'},
    'taxes': {'es': 'Impuestos SAT', 'en': 'SAT taxes'},
    'taxType': {'es': 'Tipo de impuesto', 'en': 'Tax type'},
    'regime': {'es': 'Régimen', 'en': 'Regime'},
    'regimeSimplificado': {'es': 'Simplificado', 'en': 'Simplified'},
    'regimeSimplificadoHint': {
      'es': 'ISR y IVA mensuales',
      'en': 'Monthly ISR and VAT',
    },
    'regimeTrimestral': {'es': 'Sobre las utilidades', 'en': 'On profits'},
    'regimeTrimestralHint': {
      'es': 'ISR trimestral, IVA mensual',
      'en': 'Quarterly ISR, monthly VAT',
    },
    'upcomingTaxes': {'es': 'Próximos impuestos', 'en': 'Upcoming taxes'},
    'taxDue': {'es': 'Por pagar', 'en': 'Due'},
    'taxPaid': {'es': 'Pagado', 'en': 'Paid'},
    'markPaid': {'es': 'Marcar pagado', 'en': 'Mark paid'},
    'markUnpaid': {'es': 'Marcar pendiente', 'en': 'Mark unpaid'},
    'noUpcomingTaxes': {
      'es': 'Nada pendiente para este régimen.',
      'en': 'Nothing due for this regime.',
    },
    'taxEstimateNote': {
      'es': 'Estimado con las ventas del periodo. No es asesoría fiscal.',
      'en': 'Estimated from period sales. Not tax advice.',
    },
    'taxPeriod': {'es': 'Periodo', 'en': 'Period'},
    'taxForm': {'es': 'Formulario', 'en': 'Form'},
    'taxRecorded': {'es': 'Impuesto registrado.', 'en': 'Tax recorded.'},
    'taxDeleted': {'es': 'Impuesto borrado.', 'en': 'Tax deleted.'},
    'addTax': {'es': 'Registrar impuesto', 'en': 'Record tax'},
    'taxMarkedPaid': {'es': 'Impuesto marcado como pagado.', 'en': 'Tax marked as paid.'},
    'alertLowStock': {
      'es': 'Artículos con stock bajo',
      'en': 'Items low on stock',
    },
    'alerts': {'es': 'Avisos', 'en': 'Alerts'},
    'noAlerts': {'es': 'Todo en orden.', 'en': 'All clear.'},
    'alertPetty': {'es': 'Gastos de efectivo chicos sin revisar', 'en': 'Unreviewed petty-cash expenses'},
    'alertNoReceipt': {'es': 'Gastos sin recibo', 'en': 'Expenses missing receipts'},
    'alertSpike': {'es': 'Categoría inusualmente alta', 'en': 'Category spike'},
    'alertNegative': {'es': 'Sucursal con ganancia negativa', 'en': 'Location with negative margin'},
    'loading': {'es': 'Cargando…', 'en': 'Loading…'},
    'noData': {'es': 'Sin datos para este periodo.', 'en': 'No data for this period.'},

    // ---- review
    'reviewTitle': {'es': 'Gastos por revisar', 'en': 'Expenses to review'},
    'reviewHint': {
      'es': 'Estos gastos de efectivo chicos esperan tu visto bueno.',
      'en': 'These petty-cash expenses are waiting for your OK.',
    },
    'approve': {'es': 'Aprobar', 'en': 'Approve'},
    'approved': {'es': 'Aprobado', 'en': 'Approved'},
    'approvedBy': {'es': 'Aprobado por', 'en': 'Approved by'},
    'viewReceipt': {'es': 'Ver recibo', 'en': 'View receipt'},
    'nothingToReview': {'es': 'Nada por revisar. ¡Bien!', 'en': 'Nothing to review. Nice!'},
    'refresh': {'es': 'Actualizar', 'en': 'Refresh'},
    'status': {'es': 'Estado', 'en': 'Status'},
    'retry': {'es': 'Reintentar', 'en': 'Retry'},
    'close': {'es': 'Cerrar', 'en': 'Close'},

    // ---- settings / sync / export
    'settings': {'es': 'Ajustes', 'en': 'Settings'},
    'syncLoyverse': {'es': 'Sincronizar ventas (Loyverse)', 'en': 'Sync sales (Loyverse)'},
    'syncNow': {'es': 'Sincronizar ahora', 'en': 'Sync now'},
    'importCsv': {'es': 'Importar CSV', 'en': 'Import CSV'},
    'exportQbo': {'es': 'Exportar gastos (QuickBooks CSV)', 'en': 'Export expenses (QuickBooks CSV)'},
    'staff': {'es': 'Personal', 'en': 'Staff'},
    'role': {'es': 'Rol', 'en': 'Role'},
    'owner': {'es': 'Dueño', 'en': 'Owner'},
    'manager': {'es': 'Gerente', 'en': 'Manager'},
    'staffRole': {'es': 'Empleado', 'en': 'Staff'},
    'addStaff': {'es': 'Agregar persona', 'en': 'Add person'},
    'fullname': {'es': 'Nombre completo', 'en': 'Full name'},
    'csvHint': {
      'es': 'Archivo CSV con encabezados. Te mostramos una vista previa.',
      'en': 'CSV file with headers. We show you a preview.',
    },
    'preview': {'es': 'Vista previa', 'en': 'Preview'},
    'importCount': {'es': 'filas listas para importar', 'en': 'rows ready to import'},
    'exportDone': {'es': 'Archivo descargado.', 'en': 'File downloaded.'},
    'syncDone': {'es': 'Ventas sincronizadas.', 'en': 'Sales synced.'},
    'notAvailable': {'es': 'Aún no disponible.', 'en': 'Not available yet.'},
    'import': {'es': 'Importar', 'en': 'Import'},
    'imported': {'es': 'gastos importados', 'en': 'expenses imported'},
    'skip': {'es': '— omitir —', 'en': '— skip —'},
    'mapColumns': {
      'es': 'Mapea las columnas de tu archivo:',
      'en': 'Map your file columns:',
    },
    'rowsSkipped': {
      'es': 'filas omitidas (monto inválido)',
      'en': 'rows skipped (invalid amount)',
    },
    'staffEmpty': {
      'es': 'Sin personal registrado todavía.',
      'en': 'No staff registered yet.',
    },
    'csvOnly': {
      'es': 'Solo se admiten archivos .csv',
      'en': 'Only .csv files are supported',
    },
    'pickFileFailed': {
      'es': 'No se pudo abrir el archivo.',
      'en': 'Could not open the file.',
    },
    'uploadFailed': {
      'es': 'No se pudo subir la foto.',
      'en': 'Could not upload the photo.',
    },

    // ---- Loyverse sales sync
    'register': {'es': 'Caja', 'en': 'Register'},
    'ordersNum': {'es': '# ventas', 'en': '# of sales'},
    'grossAmount': {'es': 'Venta bruta', 'en': 'Gross sales'},
    'taxAmount': {'es': 'Impuestos', 'en': 'Taxes'},
    'netAmount': {'es': 'Venta neta', 'en': 'Net sales'},
    'loyverseHint': {
      'es': 'En Loyverse Back Office: Ventas → elige el rango de fechas → '
          'Exportar (CSV). Luego importa ese archivo aquí. Las ventas con la '
          'misma fecha y caja se actualizan, no se duplican.',
      'en': 'In Loyverse Back Office: Sales → pick the date range → Export '
          '(CSV). Then import that file here. Sales with the same date and '
          'register are updated, not duplicated.',
    },
    'apiToken': {'es': 'Token de API de Loyverse', 'en': 'Loyverse API token'},
    'apiTokenHint': {
      'es': 'Pégalo aquí cuando lo tengas (Loyverse Back Office → Settings → '
          'API). Mientras tanto usa la importación CSV.',
      'en': 'Paste it here when you have one (Loyverse Back Office → '
          'Settings → API). Until then, use CSV import.',
    },
    'saveToken': {'es': 'Guardar token', 'en': 'Save token'},
    'tokenSaved': {'es': 'Token guardado en este dispositivo.', 'en': 'Token saved on this device.'},
    'salesImported': {'es': 'ventas importadas', 'en': 'sales imported'},
    'salesUpdated': {'es': 'ventas actualizadas', 'en': 'sales updated'},
    'rowsNeedDate': {
      'es': 'filas sin fecha válida (se omitieron)',
      'en': 'rows without a valid date (skipped)',
    },
    'syncedRows': {
      'es': 'filas sincronizadas',
      'en': 'rows synced',
    },
    'deleteSalesQ': {
      'es': '¿Borrar todas las ventas importadas? Esta acción no se puede '
          'deshacer.',
      'en': 'Delete all imported sales? This cannot be undone.',
    },
    'deleteAllSales': {
      'es': 'Borrar todas las ventas',
      'en': 'Delete all sales',
    },
    'deletedCount': {'es': 'ventas borradas', 'en': 'sales deleted'},
  };

  static String t(String key) => _t[key]?[lang] ?? _t[key]?['en'] ?? key;

  /// Label for a list value id, preferring the local language when the
  /// server provided one.
  static String listLabel(Map<String, dynamic> hit, String fallback) {
    final name = hit['name'];
    if (name is Map) {
      final v = name[lang] ?? name['en'] ?? name['es'];
      if (v != null) return v.toString();
    }
    if (name is String && name.isNotEmpty) return name;
    return fallback;
  }
}

/// Bilingual labels for the built-in cb* list values, so the UI reads nicely
/// even before/without server list loads.
class Labels {
  static const Map<String, Map<String, String>> location = {
    'main': {'es': 'Main Bakery', 'en': 'Main Bakery'},
    'panna': {'es': 'Panajachel', 'en': 'Panajachel'},
    'tzununa': {'es': 'Tzununa', 'en': 'Tzununa'},
    'kiosk': {'es': 'Kiosk (futuro)', 'en': 'Kiosk (future)'},
  };
  static const Map<String, Map<String, String>> category = {
    'ingredients': {'es': 'Ingredientes', 'en': 'Ingredients'},
    'packaging': {'es': 'Empaques', 'en': 'Packaging'},
    'utilities': {'es': 'Servicios', 'en': 'Utilities'},
    'rent': {'es': 'Renta', 'en': 'Rent'},
    'payroll': {'es': 'Nómina', 'en': 'Payroll'},
    'equipment': {'es': 'Equipo', 'en': 'Equipment'},
    'maintenance': {'es': 'Mantenimiento', 'en': 'Maintenance'},
    'marketing': {'es': 'Marketing', 'en': 'Marketing'},
    'taxesfees': {'es': 'Impuestos y cuotas', 'en': 'Taxes/Fees'},
    'transport': {'es': 'Transporte', 'en': 'Transport'},
    'other': {'es': 'Otro', 'en': 'Other'},
  };
  static const Map<String, Map<String, String>> paymentMethod = {
    'cash': {'es': 'Efectivo', 'en': 'Cash'},
    'pettycash': {'es': 'Efectivo chicos', 'en': 'Petty cash'},
    'card': {'es': 'Tarjeta', 'en': 'Card'},
    'transfer': {'es': 'Transferencia', 'en': 'Transfer'},
    'credit': {'es': 'Crédito / línea', 'en': 'Credit/Line of credit'},
  };
  static const Map<String, Map<String, String>> lossReason = {
    'expired': {'es': 'Vencido', 'en': 'Expired'},
    'burned': {'es': 'Se quemó', 'en': 'Burned'},
    'dropped': {'es': 'Se cayó', 'en': 'Dropped'},
    'returned': {'es': 'Devuelto', 'en': 'Returned'},
    'unsold': {'es': 'No se vendió', 'en': 'Unsold'},
    'theftunknown': {'es': 'Robo/desconocido', 'en': 'Theft/Unknown'},
  };
  static const Map<String, Map<String, String>> movementType = {
    'production': {'es': 'Producción', 'en': 'Production'},
    'sale': {'es': 'Venta', 'en': 'Sale'},
    'consumption': {'es': 'Consumo', 'en': 'Consumption'},
    'adjustment': {'es': 'Ajuste', 'en': 'Adjustment'},
    'loss': {'es': 'Merma', 'en': 'Loss'},
  };
  static const Map<String, Map<String, String>> source = {
    'manual': {'es': 'Entrada manual', 'en': 'Manual entry'},
    'csvimport': {'es': 'Importación CSV', 'en': 'CSV import'},
  };
  static const Map<String, Map<String, String>> taxType = {
    'iva': {'es': 'IVA', 'en': 'IVA'},
    'isr': {'es': 'ISR', 'en': 'ISR'},
    'iso': {'es': 'ISO', 'en': 'ISO'},
  };

  static String pick(Map<String, Map<String, String>> map, String id) {
    final m = map[id];
    if (m == null) return id;
    return m[L.lang] ?? m['en'] ?? id;
  }
}
