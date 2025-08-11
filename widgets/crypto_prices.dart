import 'package:flutter/material.dart';

class CryptoCard extends StatelessWidget {
  final String symbol;
  final double? price;

  const CryptoCard({
    super.key,
    required this.symbol,
    required this.price,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.grey[900],
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: ListTile(
        leading: const Icon(Icons.currency_bitcoin, color: Colors.orange),
        title: Text(symbol, style: const TextStyle(fontWeight: FontWeight.bold)),
        trailing: Text(
          price?.toStringAsFixed(2) ?? 'Loading...',
          style: const TextStyle(color: Colors.green, fontSize: 16),
        ),
      ),
    );
  }
}
