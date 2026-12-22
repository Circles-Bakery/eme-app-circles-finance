import 'dart:convert';
import 'package:eme_app_sdk/eme_app_sdk.dart'
    show DioUtil, FormData, MultipartFile, SignedTokenProvider;
import 'package:dio/dio.dart' show Options, ResponseType;

/// Thin client for the EME mediadb JSON REST API.
///
/// Every call carries the SDK's signed login headers (`X-tokentype: signature`
/// + `X-token`); sign-in/out lives in `eme_app_sdk` (`authProvider`).
class MediaDbApi {
  MediaDbApi({required String baseUrl})
      : _base = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';

  final String _base;

  Uri _u(String path) =>
      Uri.parse('$_base${path.startsWith('/') ? path.substring(1) : path}');

  Future<Map<String, String>> _headers([Map<String, String>? extra]) async =>
      {...await SignedTokenProvider.instance.headers(), ...?extra};

  static const _json = {'Content-Type': 'application/json'};

  /// Sends one signed request through the SDK's Dio. The SDK's Dio accepts every
  /// status code, so callers check [_Res.statusCode] themselves.
  ///
  /// On 401/403 the cached signature may have been refused (stale cache, clock
  /// skew, revoked key); the token is cleared, re-signed and the request
  /// retried once before giving up.
  Future<_Res> _send(
    String method,
    String path, {
    Object? data,
    bool json = false,
  }) async {
    Future<_Res> once() async {
      final r = await DioUtil.dio.request<String>(
        _u(path).toString(),
        data: data,
        options: Options(
          method: method,
          headers: await _headers(json ? _json : null),
          responseType: ResponseType.plain,
        ),
      );
      return _Res(r.statusCode ?? 0, r.data ?? '');
    }

    final r = await once();
    if (r.statusCode == 401 || r.statusCode == 403) {
      await SignedTokenProvider.instance.clear();
      return once();
    }
    return r;
  }

  // ------------------------------------------------------------------ lists

  /// Loads the values of a list-type field (e.g. cblocation) as id/label pairs.
  Future<List<ListValue>> loadList(String listId) async {
    final r = await _send(
      'POST',
      '/services/lists/search/$listId',
      json: true,
      data: jsonEncode({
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
    final r = await _send('POST', '/services/lists/search/$searchType',
        json: true, data: jsonEncode(body));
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
    final r = await _send('GET', '/services/lists/data/$searchType/$id');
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
    final r = await _send(
      'PUT',
      '/services/lists/data/$searchType/$id',
      json: true,
      data: jsonEncode(data),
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
    final r = await _send('DELETE', '/services/lists/data/$searchType/$id');
    if (r.statusCode != 200) {
      throw ApiException('delete $searchType/$id: http ${r.statusCode}');
    }
  }

  // ---------------------------------------------------------------- receipts

  /// Uploads a receipt photo (multipart). Returns the asset id to store in
  /// cbexpense.receipt, plus a display url.
  Future<UploadedAsset> uploadReceipt(List<int> bytes, String filename) async {
    final r = await _send(
      'POST',
      '/services/module/entityasset/upload',
      data: FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
      }),
    );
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

class _Res {
  final int statusCode;
  final String body;
  const _Res(this.statusCode, this.body);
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
