import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';

class BinanceWebSocketService {
  static WebSocketChannel connectToTicker(String symbol) {
    final streamUrl = 'wss://stream.binance.com:9443/ws/${symbol.toLowerCase()}@ticker';
    return WebSocketChannel.connect(Uri.parse(streamUrl));
  }
}
