
import 'package:flutter/material.dart';

void main() {
  runApp(const BtcSignalApp());
}

class BtcSignalApp extends StatelessWidget {
  const BtcSignalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'BTC Sinyal V2',
      theme: ThemeData.dark(),
      home: const Scaffold(
        backgroundColor: Color(0xFF080B12),
        body: Center(
          child: Text(
            'BTC SİNYAL V2',
            style: TextStyle(
              color: Color(0xFFF0B90B),
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
