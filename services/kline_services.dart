import 'dart:convert';
import 'package:http/http.dart' as http;

class KlineService {
  static Future<List<List<dynamic>>> fetchKlineData(String symbol, String interval) async {
    final url = Uri.parse(
        'https://api.binance.com/api/v3/klines?symbol=$symbol&interval=$interval&limit=50');

    final response = await http.get(url);

    if (response.statusCode == 200) {
      final List data = json.decode(response.body);
      return data.map((e) => e as List<dynamic>).toList();
    } else {
      throw Exception('Failed to load Kline data');
    }
  }
}
