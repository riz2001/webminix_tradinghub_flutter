import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/web_socket.dart';
import 'candlestick_screen.dart';
import 'services/notification-service.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  List<Map<String, dynamic>> favoriteList = [];
final List<Map<String, String>> cryptoList = [
  {'name': 'Bitcoin', 'symbol': 'BTCUSDT'},
  {'name': 'Ethereum', 'symbol': 'ETHUSDT'},
  {'name': 'Binance Coin', 'symbol': 'BNBUSDT'},
  {'name': 'Ripple', 'symbol': 'XRPUSDT'},
  {'name': 'Cardano', 'symbol': 'ADAUSDT'},
  {'name': 'Solana', 'symbol': 'SOLUSDT'},
  {'name': 'Polkadot', 'symbol': 'DOTUSDT'},
  {'name': 'Dogecoin', 'symbol': 'DOGEUSDT'},
  {'name': 'Avalanche', 'symbol': 'AVAXUSDT'},
  {'name': 'Chainlink', 'symbol': 'LINKUSDT'},
  {'name': 'Polygon', 'symbol': 'MATICUSDT'},
  {'name': 'Litecoin', 'symbol': 'LTCUSDT'},
];

  @override
  void initState() {
    super.initState();
    _loadFavorites();
    _saveDeviceToken();
  }

  Future<void> _saveDeviceToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final token = await FirebaseMessaging.instance.getToken();
    if (token != null) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({'fcmToken': token}, SetOptions(merge: true));
    }
  }

  Future<void> _loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = prefs.getStringList('favorites') ?? [];
    favoriteList = jsonList
        .map((e) => json.decode(e) as Map<String, dynamic>)
        .toList();
    setState(() {});
  }

  Future<void> _saveFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = favoriteList.map(json.encode).toList();
    await prefs.setStringList('favorites', jsonList);
  }

  bool isFavorited(String symbol) =>
      favoriteList.any((e) => e['symbol'] == symbol);

  Map<String, dynamic>? getFavorite(String symbol) =>
      favoriteList.firstWhere(
        (e) => e['symbol'] == symbol,
        orElse: () => {},
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(['Crypto', 'Forex', 'Favorites'][_selectedIndex])),
      body: _buildTabContent(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
        selectedItemColor: Colors.deepPurple,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.currency_bitcoin), label: 'Crypto'),
          BottomNavigationBarItem(icon: Icon(Icons.show_chart), label: 'Forex'),
          BottomNavigationBarItem(icon: Icon(Icons.star), label: 'Favorites'),
        ],
      ),
    );
  }

  Widget _buildTabContent() {
    switch (_selectedIndex) {
      case 0:
        return _buildCryptoTab();
      case 2:
        if (favoriteList.isEmpty) {
          return const Center(child: Text('⭐ No favorites yet'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: favoriteList.length,
          itemBuilder: (c, i) {
            final sym = favoriteList[i]['symbol'];
            final name = cryptoList.firstWhere(
              (e) => e['symbol'] == sym,
              orElse: () => {'name': sym},
            )['name'];
            return _buildLiveCryptoCard(name!, sym);
          },
        );
      default:
        return const Center(child: Text('💱 Forex data coming soon...'));
    }
  }

  Widget _buildCryptoTab() {
    return RefreshIndicator(
      onRefresh: () async => setState(() {}),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: cryptoList.length,
        itemBuilder: (c, i) {
          final e = cryptoList[i];
          return _buildLiveCryptoCard(e['name']!, e['symbol']!);
        },
        
      ),
    );
  }

Widget _buildLiveCryptoCard(String name, String symbol) {
  final channel = BinanceWebSocketService.connectToTicker(symbol);

  return StreamBuilder(
    stream: channel.stream,
    builder: (context, snapshot) {
      String priceText = 'Loading...';
      double? livePrice;

      if (snapshot.hasData) {
        final data = json.decode(snapshot.data as String);
        livePrice = double.tryParse(data['c']);

        if (livePrice != null) {
          priceText = '\$${livePrice.toStringAsFixed(2)}';

          final fav = getFavorite(symbol);
          print('🔍 Favorite for $symbol: $fav');

          if (fav != null && fav['alertPrice'] != null && fav['notified'] != true) {
            final target = fav['alertPrice'] as double;
            print('🎯 Target alert price for $symbol: $target');

            if (livePrice >= target) {
              print('📈 $symbol reached $livePrice (target: $target) → Triggering alert');

              showLocalNotification(
                '🔔 $symbol Alert!',
                '$symbol has crossed your alert price of \$$target',
              );

              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  setState(() {
                    fav['notified'] = true;
                  });
                  _saveFavorites();
                }
              });
            }
          }
        }
      }

        return Card(
          color: Colors.grey.shade900,
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: const Icon(Icons.currency_bitcoin, color: Colors.amber),
            title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(symbol),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(priceText, style: const TextStyle(fontSize: 16, color: Colors.greenAccent)),
                IconButton(
                  icon: Icon(isFavorited(symbol) ? Icons.star : Icons.star_border, color: Colors.yellow),
                  onPressed: () {
                    setState(() {
                      if (isFavorited(symbol)) {
                        favoriteList.removeWhere((e) => e['symbol'] == symbol);
                      } else {
                        favoriteList.add({'symbol': symbol, 'alertPrice': null, 'notified': false});
                      }
                    });
                    _saveFavorites();
                  },
                ),
                if (isFavorited(symbol))
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.cyanAccent),
                    onPressed: () async {
                      final controller = TextEditingController(
                        text: getFavorite(symbol)?['alertPrice']?.toString() ?? '',
                      );
                      final val = await showDialog<double>(
                        context: context,
                        builder: (_) => AlertDialog(
                          title: Text('Set alert for $symbol'),
                          content: TextField(
                            controller: controller,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Price Alert'),
                          ),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                            TextButton(
                              onPressed: () {
                                Navigator.pop(context, double.tryParse(controller.text));
                              },
                              child: const Text('Save'),
                            ),
                          ],
                        ),
                      );
                      if (val != null) {
                        setState(() {
                          final idx = favoriteList.indexWhere((e) => e['symbol'] == symbol);
                          favoriteList[idx]['alertPrice'] = val;
                          favoriteList[idx]['notified'] = false;
                        });
                        _saveFavorites();
                      }
                    },
                  ),
              ],
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => CandlestickChartScreen(symbol: symbol)),
            ),
          ),
        );
      },
    );
  }

  Future<void> _triggerFirestoreAlert(String symbol, double price) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    await FirebaseFirestore.instance.collection('alerts').add({
      'userId': uid,
      'symbol': symbol,
      'targetPrice': price,
      'triggered': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}
