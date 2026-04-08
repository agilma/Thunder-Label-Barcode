import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/item.dart';

/// Service for communicating with ERPNext REST API.
class ApiService {
  String _baseUrl;
  String _apiKey;
  String _apiSecret;

  ApiService({
    required String baseUrl,
    required String apiKey,
    required String apiSecret,
  }) : _baseUrl = baseUrl.endsWith('/')
           ? baseUrl.substring(0, baseUrl.length - 1)
           : baseUrl,
       _apiKey = apiKey,
       _apiSecret = apiSecret;

  // ── Configuration ─────────────────────────────────────────────────────────

  void configure({
    required String baseUrl,
    required String apiKey,
    required String apiSecret,
  }) {
    _baseUrl = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    _apiKey = apiKey;
    _apiSecret = apiSecret;
  }

  Map<String, String> get _headers => {
    'Authorization': 'token $_apiKey:$_apiSecret',
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  // ── Connectivity ──────────────────────────────────────────────────────────

  Future<bool> testConnection() async {
    try {
      final uri = Uri.parse('$_baseUrl/api/method/frappe.auth.get_logged_user');
      final res = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 10));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ── Items ─────────────────────────────────────────────────────────────────

  /// Fetch inner parents from custom history child table for cross-searching
  Future<List<String>> _fetchParentsFromHistory(String searchStr) async {
    final params = <String, dynamic>{
      'fields': jsonEncode(['parent']),
      'filters': jsonEncode([
        ['origin_item_code', 'like', '%$searchStr%']
      ]),
      'limit': '50', // Cap at 50 to avoid massive in-queries
    };

    final uri = Uri.parse('$_baseUrl/api/resource/custom_origin_item_code_history')
        .replace(queryParameters: params);

    try {
      final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final data = body['data'] as List<dynamic>? ?? [];
        return data.map((d) => d['parent']?.toString() ?? '').where((s) => s.isNotEmpty).toList();
      }
    } catch (_) {
      // Ignore if child table API fails or doesn't exist
    }
    return [];
  }

  /// Fetch items from ERPNext with optional filters.
  Future<List<Item>> fetchItems({
    String? search,
    String? brand,
    String? itemGroup,
    int limit = 50,
    int offset = 0,
  }) async {
    final filters = <dynamic>[];
    Object? orFilters;

    if (search != null && search.isNotEmpty) {
      final parentList = await _fetchParentsFromHistory(search);
      
      final orList = <dynamic>[
        ['item_name', 'like', '%$search%'],
        ['item_code', 'like', '%$search%'],
      ];
      
      if (parentList.isNotEmpty) {
        orList.add(['name', 'in', parentList]);
      }
      
      orFilters = orList;
    }

    if (brand != null && brand.isNotEmpty) {
      filters.add(['brand', 'like', '%$brand%']);
    }
    if (itemGroup != null && itemGroup.isNotEmpty) {
      filters.add(['item_group', 'like', '%$itemGroup%']);
    }

    final params = <String, dynamic>{
      'fields': jsonEncode([
        'item_code',
        'item_name',
        'description',
        'item_group',
        'brand',
        'stock_uom',
        'standard_rate',
        'valuation_rate',
      ]),
      'limit': limit.toString(),
      'limit_start': offset.toString(),
      'order_by': 'item_name asc',
    };

    if (filters.isNotEmpty) {
      params['filters'] = jsonEncode(filters);
    }
    
    if (orFilters != null) {
      params['or_filters'] = jsonEncode(orFilters);
    }

    final uri = Uri.parse(
      '$_baseUrl/api/resource/Item',
    ).replace(queryParameters: params);

    try {
      final res = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 15));

      if (res.statusCode != 200) {
        print('API Error fetchItems. Status: ${res.statusCode}, Body: ${res.body}');
        throw ApiException(
          'Failed to fetch items: HTTP ${res.statusCode} - ${res.body}',
          res.statusCode,
        );
      }

      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final data = body['data'] as List<dynamic>? ?? [];

      // Fetch detailed item info (including barcodes) for each item
      final items = <Item>[];
      for (final d in data) {
        try {
          final detail = await fetchItemDetail(d['name']?.toString() ?? d['item_code'].toString());
          items.add(detail);
        } catch (_) {
          items.add(Item.fromJson(d as Map<String, dynamic>));
        }
      }
      return items;
    } catch (e) {
      print('Network or API Error: $e');
      rethrow;
    }
  }

  /// Fetch single item detail including barcodes child table.
  Future<Item> fetchItemDetail(String itemCode) async {
    final uri = Uri.parse(
      '$_baseUrl/api/resource/Item/${Uri.encodeComponent(itemCode)}',
    );

    final res = await http
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 10));

    if (res.statusCode != 200) {
      print('API Error fetchItemDetail. Status: ${res.statusCode}, Body: ${res.body}');
      throw ApiException('Item not found: $itemCode - ${res.body}', res.statusCode);
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return Item.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// Search items by barcode value.
  Future<Item?> findItemByBarcode(String barcode) async {
    final params = {
      'fields': jsonEncode(['name', 'item_code']),
      'filters': jsonEncode([
        ['barcode', '=', barcode],
      ]),
      'limit': '1',
    };

    final uri = Uri.parse(
      '$_baseUrl/api/resource/Item',
    ).replace(queryParameters: params);

    final res = await http
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 10));

    if (res.statusCode != 200) return null;

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final data = body['data'] as List<dynamic>?;
    if (data == null || data.isEmpty) return null;

    final itemCode =
        data.first['name']?.toString() ?? data.first['item_code']?.toString();
    if (itemCode == null) return null;

    return fetchItemDetail(itemCode);
  }
}

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, [this.statusCode]);

  @override
  String toString() => 'ApiException: $message (status: $statusCode)';
}
