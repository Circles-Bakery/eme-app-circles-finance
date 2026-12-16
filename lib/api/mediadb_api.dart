import 'dart:convert';
import 'package:http/http.dart' as http;

/// Thin client for the EME mediadb JSON REST API.
///
/// Runs same-origin with the EME server (deployed under /site/<app>/), so the
/// browser session cookie authenticates every call — no tokens in the app.
class MediaDbApi {
  MediaDbApi({String? baseUrl})
      : _base = baseUrl ?? Uri.base.resolve('/site/mediadb').toString();

  final String _base;

  Uri _u(String path) => Uri.parse('$_base$path');

  Map<String, String> get _jsonHeaders =>
      {'Content-Type': 'application/json'};

  // ---------------------------------------------------------------- session

  /// Returns the logged-in user id, or null when not signed in.
  Future<String?> currentUser() async {
    try {
      final r = await http.get(_u('/services/authentication/user.json'));
      if (r.statusCode != 200) return null;
      final m = jsonDecode(r.body);
      final u = m['user'];
      if (u is String) return u;
      if (u is Map && u['id'] != null) return u['id'].toString();
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Step 1 of email-code login: asks the server to email a 6-digit code.
  /// Accepts a username OR an email address. Returns the username the code
  /// was issued for; throws [AuthException] when the server could not send.
  Future<String> sendLoginCode(String account) async {
    final isEmail = account.contains('@');
    final r = await http.post(
      _u('/services/authentication/sendusercode.json'),
      body: isEmail ? {'email': account} : {'username': account},
    );
    if (r.statusCode != 200) {
      throw AuthException('send code http ${r.statusCode}');
    }
    // The server answers 200 even on failure, with a JSON status body
    // (ok | nouser | error) — or an empty body when the account is unknown.
    final body = r.body.trim();
    if (body.isEmpty) {
      throw AuthException('no account found for "$account"');
    }
    final m = jsonDecode(body);
    final resp = m['response'] ?? {};
    final status = resp['status'];
    if (status == 'ok') {
      return resp['username']?.toString() ?? account;
    }
    if (status == 'nouser') {
      throw AuthException('no account found for "$account"');
    }
    throw AuthException(resp['error']?.toString() ?? 'send code failed');
  }

  /// Step 2: exchanges the emailed code for a session cookie.
  /// Returns the user id on success, throws [AuthException] otherwise.
  Future<String> loginWithCode(String username, String code) async {
    final r = await http.post(
      _u('/services/authentication/login.json'),
      body: {'accountname': username, 'templogincode': code},
    );
    if (r.statusCode != 200) {
      throw AuthException('login http ${r.statusCode}');
    }
    final m = jsonDecode(r.body);
    final status = m['response']?['status'];
    if (status != 'ok') {
      throw AuthException(m['error']?.toString() ?? 'login failed');
    }
    return m['response']['user']?.toString() ?? username;
  }

  Future<void> logout() async {
    try {
      await http.get(_u('/services/authentication/logout.json'));
    } catch (_) {}
  }

  // ------------------------------------------------------------------ lists

  /// Loads the values of a list-type field (e.g. cblocation) as id/label pairs.
  Future<List<ListValue>> loadList(String listId) async {
    final r = await http.post(
      _u('/services/lists/search/$listId'),
      headers: _jsonHeaders,
      body: jsonEncode({
        'page': '1',
        'hitsperpage': '200',
        'query': {
          'terms': [
            {'field': 'id', 'operation': 'matches', 'value': '*'}
          ]
        }
      }),
    );
    if (r.statusCode != 200) {
      throw ApiException('loadList $listId: http ${r.statusCode}');
    }
    final m = jsonDecode(r.body);
    final out = <ListValue>[];
    for (final hit in (m['results'] as List? ?? [])) {
      final name = hit['name'];
      String label = hit['id']?.toString() ?? '';
      if (name is String) {
        label = name;
      } else if (name is Map && name['en'] != null) {
        label = name['en'].toString();
      }
      out.add(ListValue(id: hit['id'].toString(), label: label));
    }
    out.sort((a, b) => a.label.compareTo(b.label));
    return out;
  }

  // ----------------------------------------------------------------- search

  /// Runs a search on [searchType]. [terms] follow the API JSON shape:
  /// {field, operation, value | afterDate/beforeDate | lowval/highval}.
  ///
  /// [sortBy] is SQL-style ("date desc", "name asc"). NOTE: the server only
  /// honors sorting through the `orqueries` body path with a
  /// "<searchtype>sortby" key valued "<field>Up"/"<field>Down" — a URL
  /// ?sortby= parameter is ignored. We translate here.
  Future<SearchPage> search(
    String searchType, {
    List<Map<String, dynamic>> terms = const [],
    int page = 1,
    int hitsPerPage = 50,
    String? sortBy,
  }) async {
    final effectiveTerms = terms.isEmpty
        ? const [
            {'field': 'id', 'operation': 'matches', 'value': '*'}
          ]
        : terms;
    final body = <String, dynamic>{
      'page': '$page',
      'hitsperpage': '$hitsPerPage',
    };
    if (sortBy != null) {
      final parts = sortBy.trim().split(RegExp(r'\s+'));
      final field = parts.first;
      final descending = parts.length < 2 || !parts[1].toLowerCase().startsWith('a');
      body['${searchType}sortby'] = '${field}Down';
      if (!descending) body['${searchType}sortby'] = '${field}Up';
      body['orqueries'] = [
        {'terms': effectiveTerms},
      ];
    } else {
      body['query'] = {'terms': effectiveTerms};
    }
    final r = await http.post(
        _u('/services/lists/search/$searchType'),
        headers: _jsonHeaders,
        body: jsonEncode(body));
    if (r.statusCode != 200) {
      throw ApiException('search $searchType: http ${r.statusCode}');
    }
    final m = jsonDecode(r.body);
    final resp = m['response'] ?? {};
    if (resp['status'] == 'error') {
      throw ApiException('search $searchType: ${resp['details']}');
    }
    return SearchPage(
      totalHits: (resp['totalhits'] as num?)?.toInt() ?? 0,
      results: (m['results'] as List? ?? [])
          .map((h) => Map<String, dynamic>.from(h as Map))
          .toList(),
    );
  }

  // ------------------------------------------------------------------- CRUD

  Future<Map<String, dynamic>?> load(String searchType, String id) async {
    final r = await http.get(_u('/services/lists/data/$searchType/$id'));
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) {
      throw ApiException('load $searchType/$id: http ${r.statusCode}');
    }
    final m = jsonDecode(r.body);
    final res = m['response'];
    if (res is Map && res['status'] == 'error') {
      throw ApiException('load $searchType/$id: ${res['details']}');
    }
    return m['data'] is Map
        ? Map<String, dynamic>.from(m['data'] as Map)
        : (m['results'] is List && (m['results'] as List).isNotEmpty
            ? Map<String, dynamic>.from((m['results'] as List).first as Map)
            : null);
  }

  /// Creates or updates a row. Returns the row id (server-generated for new
  /// rows — the id you pass in the path is NOT always honored).
  Future<String> save(String searchType, String id, Map<String, dynamic> data) async {
    final r = await http.put(
      _u('/services/lists/data/$searchType/$id'),
      headers: _jsonHeaders,
      body: jsonEncode(data),
    );
    if (r.statusCode != 200) {
      throw ApiException('save $searchType: http ${r.statusCode}');
    }
    final m = jsonDecode(r.body);
    final res = m['response'] ?? {};
    if (res['status'] == 'error') {
      throw ApiException('save $searchType: ${res['details']}');
    }
    return res['id']?.toString() ?? id;
  }

  Future<void> delete(String searchType, String id) async {
    final r = await http.delete(_u('/services/lists/data/$searchType/$id'));
    if (r.statusCode != 200) {
      throw ApiException('delete $searchType/$id: http ${r.statusCode}');
    }
  }

  // ---------------------------------------------------------------- receipts

  /// Uploads a receipt photo (multipart). Returns the asset id to store in
  /// cbexpense.receipt, plus a display url.
  Future<UploadedAsset> uploadReceipt(List<int> bytes, String filename) async {
    final request = http.MultipartRequest(
      'POST',
      _u('/services/module/entityasset/upload'),
    );
    request.files.add(http.MultipartFile.fromBytes('file', bytes, filename: filename));
    final streamed = await request.send();
    final r = await http.Response.fromStream(streamed);
    if (r.statusCode != 200) {
      throw ApiException('upload receipt: http ${r.statusCode}');
    }
    final m = jsonDecode(r.body);
    if (m['response']?['status'] != 'ok') {
      throw ApiException('upload receipt: ${m['response']?['error']}');
    }
    final a = m['asset'];
    return UploadedAsset(
      id: a['id'].toString(),
      mediaUrl: a['mediaurl']?.toString() ?? '',
      filename: a['filename']?.toString() ?? filename,
    );
  }

  /// Direct link to a stored receipt image.
  String receiptUrl(String assetId) =>
      '${_base}services/module/asset/downloads/id/$assetId';
}

class ListValue {
  final String id;
  final String label;
  const ListValue({required this.id, required this.label});
}

class SearchPage {
  final int totalHits;
  final List<Map<String, dynamic>> results;
  const SearchPage({required this.totalHits, required this.results});
}

class UploadedAsset {
  final String id;
  final String mediaUrl;
  final String filename;
  const UploadedAsset({required this.id, required this.mediaUrl, required this.filename});
}

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

class AuthException implements Exception {
  final String message;
  AuthException(this.message);
  @override
  String toString() => message;
}
