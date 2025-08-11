import 'dart:convert';
import 'package:http/http.dart' as http;

class BinanceService {
  static const String baseUrl = 'https://api.binance.com/api/v3';

  static Future<double?> fetchCurrentPrice(String symbol) async {
    final url = Uri.parse('$baseUrl/ticker/price?symbol=$symbol');

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return double.tryParse(data['price']);
      }
    } catch (e) {
      print('Error fetching $symbol: $e');
    }

    return null;
  }
}
