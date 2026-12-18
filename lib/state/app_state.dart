import 'package:eme_app_sdk/eme_app_sdk.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/mediadb_api.dart';
import '../config.dart';
import '../l10n/strings.dart';
import '../models/models.dart';

/// The mediadb client. Every request is signed by the SDK's
/// [SignedTokenProvider]; there is no per-app session handling.
final apiProvider = Provider<MediaDbApi>(
  (ref) => MediaDbApi(baseUrl: '$emeServer/site/mediadb/'),
);

/// The signed-in user's username (null when signed out).
final userIdProvider = Provider<String?>((ref) {
  final user = ref.watch(authProvider.select((s) => s.user));
  if (user == null) return null;
  return user.username;
});

/// UI language ([L.es] or [L.en]).
class LanguageNotifier extends Notifier<String> {
  @override
  String build() => L.lang;

  void set(String lang) {
    L.lang = lang;
    state = lang;
  }
}

final languageProvider =
    NotifierProvider<LanguageNotifier, String>(LanguageNotifier.new);

/// The signed-in user's role from cbrole (the very first user becomes the
/// owner, everyone else defaults to manager).
final roleProvider = FutureProvider<String>((ref) async {
  final username = ref.watch(userIdProvider);
  if (username == null) return 'staff';
  final api = ref.watch(apiProvider);
  try {
    final page = await api.search('cbrole',
        terms: [
          {'field': 'username', 'operation': 'exact', 'value': username},
        ],
        hitsPerPage: 1);
    if (page.results.isNotEmpty) {
      return StaffRole.fromMap(username, page.results.first).role;
    }
    final any = await api.search('cbrole', hitsPerPage: 1);
    return any.results.isEmpty ? 'owner' : 'manager';
  } catch (_) {
    return 'owner';
  }
});

final isOwnerProvider =
    Provider<bool>((ref) => ref.watch(roleProvider).value == 'owner');

final isManagerProvider = Provider<bool>((ref) {
  final role = ref.watch(roleProvider).value;
  return role == 'owner' || role == 'manager';
});

/// Dropdown values of a list-type field (e.g. cblocation), loaded once.
final listValuesProvider =
    FutureProvider.family<List<ListValue>, String>((ref, id) {
  return ref.watch(apiProvider).loadList(id);
});

/// Loads every staff member's role from cbrole.
Future<List<StaffRole>> loadStaff(MediaDbApi api) async {
  try {
    final page = await api.search('cbrole',
        terms: [
          {'field': 'username', 'operation': 'matches', 'value': '*'}
        ],
        hitsPerPage: 200);
    return page.results
        .map((m) => StaffRole.fromMap(
            m['id']?.toString() ?? m['username']?.toString() ?? '', m))
        .toList();
  } catch (_) {
    return [];
  }
}
