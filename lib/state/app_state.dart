import 'package:flutter/foundation.dart';

import '../api/mediadb_api.dart';
import '../l10n/strings.dart';
import '../models/models.dart';

/// App-wide state: who is signed in, their role, and the UI language.
class AppState extends ChangeNotifier {
  AppState(this.api);

  final MediaDbApi api;

  String? _userId;
  String? get userId => _userId;
  bool get isSignedIn => _userId != null;

  String _role = 'staff';
  String get role => _role;
  bool get isOwner => _role == 'owner';
  bool get isManager => _role == 'owner' || _role == 'manager';

  String _lang = L.es;
  String get lang => _lang;

  List<StaffRole> _staff = [];
  List<StaffRole> get staff => _staff;

  // Dropdown values cached after first load.
  final Map<String, Future<List<ListValue>>> _lists = {};
  Future<List<ListValue>> list(String id) {
    return _lists.putIfAbsent(id, () => api.loadList(id));
  }

  Future<List<ListValue>> listsCached(String id) => list(id);

  void setLanguage(String lang) {
    _lang = lang;
    L.lang = lang;
    notifyListeners();
  }

  /// Loads the signed-in user's role from cbrole (defaults to owner for the
  /// very first user, manager otherwise).
  Future<void> loadSession() async {
    final user = await api.currentUser();
    if (user == null) {
      _userId = null;
      notifyListeners();
      return;
    }
    _userId = user;
    await loadRole(user);
    notifyListeners();
  }

  Future<void> loadRole(String username) async {
    try {
      final page = await api.search('cbrole',
          terms: [
            {'field': 'username', 'operation': 'exact', 'value': username},
          ],
          hitsPerPage: 1);
      if (page.results.isNotEmpty) {
        _role = StaffRole.fromMap(username, page.results.first).role;
      } else {
        // First signed-in person becomes the owner.
        final any = await api.search('cbrole', hitsPerPage: 1);
        _role = any.results.isEmpty ? 'owner' : 'manager';
      }
    } catch (_) {
      _role = 'owner';
    }
  }

  Future<void> loadStaff() async {
    try {
      final page = await api.search('cbrole',
          terms: [
            {'field': 'username', 'operation': 'matches', 'value': '*'}
          ],
          hitsPerPage: 200);
      _staff = page.results
          .map((m) => StaffRole.fromMap(
              m['id']?.toString() ?? m['username']?.toString() ?? '', m))
          .toList();
    } catch (_) {
      _staff = [];
    }
    notifyListeners();
  }

  Future<void> signIn(String username, String code) async {
    final user = await api.loginWithCode(username, code);
    _userId = user;
    await loadRole(user);
    notifyListeners();
  }

  Future<void> signOut() async {
    await api.logout();
    _userId = null;
    _role = 'staff';
    notifyListeners();
  }
}
