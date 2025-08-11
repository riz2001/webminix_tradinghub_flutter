import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:candlesticks/candlesticks.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

Future<void> storeAlertToFirebase(String symbol, double price) async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return;

  await FirebaseFirestore.instance.collection('alerts').add({
    'uid': user.uid,
    'symbol': symbol,
    'targetPrice': price,
    'createdAt': FieldValue.serverTimestamp(),
    'notified': false,
  });
}

class CandlestickChartScreen extends StatefulWidget {
  final String symbol;
  const CandlestickChartScreen({super.key, required this.symbol});

  @override
  State<CandlestickChartScreen> createState() => _CandlestickChartScreenState();
}

class _CandlestickChartScreenState extends State<CandlestickChartScreen> {
  List<Candle> candles = [];
  String selectedInterval = '1h';
  final TextEditingController alertController = TextEditingController();
  double? alertPrice;
  late WebSocketChannel channel;

  final Map<String, int> intervalLimits = {
    '1m': 120,
    '15m': 250,
    '1h': 300,
    '4h': 300,
    '1d': 180,
  };

  final List<String> intervals = ['1m', '15m', '1h', '4h', '1d'];

  @override
  void initState() {
    super.initState();
    fetchCandles(widget.symbol, selectedInterval);
    connectWebSocket();
  }

  void connectWebSocket() {
    final lowerSymbol = widget.symbol.toLowerCase();
    channel = WebSocketChannel.connect(
      Uri.parse('wss://stream.binance.com:9443/ws/$lowerSymbol@ticker'),
    );

    channel.stream.listen((data) {
      final parsed = json.decode(data);
      final currentPrice = double.tryParse(parsed['c']) ?? 0.0;

      if (alertPrice != null &&
          (currentPrice >= alertPrice! || currentPrice <= alertPrice!)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '🚨 ${widget.symbol} reached \$${alertPrice!.toStringAsFixed(2)}',
            ),
          ),
        );
        alertPrice = null;
        alertController.clear();
      }
    });
  }

  Future<void> fetchCandles(String symbol, String interval) async {
    final limit = intervalLimits[interval] ?? 100;
    final url = Uri.parse(
        'https://api.binance.com/api/v3/klines?symbol=$symbol&interval=$interval&limit=$limit');

    final response = await http.get(url);

    if (response.statusCode == 200 && response.body.isNotEmpty) {
      final List<dynamic> data = jsonDecode(response.body);
      final List<Candle> loaded = data.map((e) {
        return Candle(
          date: DateTime.fromMillisecondsSinceEpoch(e[0]),
          open: double.parse(e[1]),
          high: double.parse(e[2]),
          low: double.parse(e[3]),
          close: double.parse(e[4]),
          volume: double.parse(e[5]),
        );
      }).toList();

      setState(() {
        candles = loaded;
        selectedInterval = interval;
      });
    } else {
      print("❌ Error fetching candles: ${response.body}");
    }
  }

  @override
  void dispose() {
    channel.sink.close();
    alertController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.symbol} ($selectedInterval)'),
        actions: [
          DropdownButton<String>(
            value: selectedInterval,
            items: intervals
                .map((interval) =>
                    DropdownMenuItem(value: interval, child: Text(interval)))
                .toList(),
            onChanged: (newInterval) {
              if (newInterval != null) {
                fetchCandles(widget.symbol, newInterval);
              }
            },
            underline: const SizedBox(),
            dropdownColor: Colors.black,
            iconEnabledColor: Colors.white,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: candles.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : Candlesticks(candles: candles),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: alertController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: "Set Price Alert (\$)",
                      filled: true,
                      fillColor: Colors.grey.shade900,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () async {
                    final value =
                        double.tryParse(alertController.text.trim());
                    if (value != null) {
                      setState(() => alertPrice = value); // ✅ local alert
                      await storeAlertToFirebase(widget.symbol, value); // ✅ Firebase
                      alertController.clear();

                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '🔔 Alert set for \$${value.toStringAsFixed(2)}',
                          ),
                        ),
                      );
                    }
                  },
                  child: const Text("Set"),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
