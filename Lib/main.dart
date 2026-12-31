
import 'package:flutter/material.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BtcSignalApp());
}

class BtcSignalApp extends StatelessWidget {
  const BtcSignalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'BTC Sinyal V2',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF080B12),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFF0B90B),
          secondary: Color(0xFF00C087),
          surface: Color(0xFF151A23),
        ),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF080B12),
        title: const Row(
          children: [
            Icon(Icons.candlestick_chart, color: Color(0xFFF0B90B)),
            SizedBox(width: 9),
            Text(
              'BTC SİNYAL',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
            SizedBox(width: 7),
            Text(
              'V2',
              style: TextStyle(
                color: Color(0xFFF0B90B),
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Icon(Icons.notifications_none, color: Colors.white70),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: const [
            ConnectionCard(),
            SizedBox(height: 16),
            PriceCard(),
            SizedBox(height: 16),
            TimeframeSelector(),
            SizedBox(height: 16),
            ChartPlaceholder(),
            SizedBox(height: 16),
            IndicatorSection(),
            SizedBox(height: 16),
            LiquidationCard(),
            SizedBox(height: 20),
            Disclaimer(),
          ],
        ),
      ),
    );
  }
}

class ConnectionCard extends StatelessWidget {
  const ConnectionCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF151A23),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        children: [
          Icon(Icons.circle, color: Colors.orange, size: 10),
          SizedBox(width: 9),
          Text('Binance bağlantısı hazırlanıyor'),
          Spacer(),
          Text(
            'OFFLINE',
            style: TextStyle(color: Colors.orange, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class PriceCard extends StatelessWidget {
  const PriceCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF202A3A), Color(0xFF151A23)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('BTC / USDT', style: TextStyle(color: Colors.white70)),
          SizedBox(height: 12),
          Text(
            'Canlı veri bekleniyor',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 10),
          Text(
            'Binance Futures',
            style: TextStyle(color: Color(0xFFF0B90B)),
          ),
        ],
      ),
    );
  }
}

class TimeframeSelector extends StatelessWidget {
  const TimeframeSelector({super.key});

  @override
  Widget build(BuildContext context) {
    return const Wrap(
      spacing: 9,
      children: [
        TimeChip(label: '1m', selected: false),
        TimeChip(label: '5m', selected: true),
        TimeChip(label: '15m', selected: false),
        TimeChip(label: '1h', selected: false),
        TimeChip(label: '4h', selected: false),
        TimeChip(label: '1d', selected: false),
      ],
    );
  }
}

class TimeChip extends StatelessWidget {
  final String label;
  final bool selected;

  const TimeChip({
    super.key,
    required this.label,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFFF0B90B) : const Color(0xFF151A23),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: selected ? Colors.black : Colors.white70,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class ChartPlaceholder extends StatelessWidget {
  const ChartPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 270,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF151A23),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'BTCUSDT Grafik',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          Expanded(
            child: Center(
              child: Icon(
                Icons.show_chart,
                size: 65,
                color: Color(0xFFF0B90B),
              ),
            ),
          ),
          Center(
            child: Text(
              'Canlı mum grafiği bağlantısı sonraki aşamada eklenecek',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class IndicatorSection extends StatelessWidget {
  const IndicatorSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'TEKNİK ANALİZ',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 12),
        Row(
          children: const [
            Expanded(child: IndicatorCard(title: 'RSI', value: '--')),
            SizedBox(width: 10),
            Expanded(child: IndicatorCard(title: 'MACD', value: '--')),
            SizedBox(width: 10),
            Expanded(child: IndicatorCard(title: 'EMA', value: '9 / 21')),
          ],
        ),
        const SizedBox(height: 10),
        const IndicatorCard(
          title: 'BOLLINGER BANDS',
          value: 'Veri bekleniyor',
        ),
      ],
    );
  }
}

class IndicatorCard extends StatelessWidget {
  final String title;
  final String value;

  const IndicatorCard({
    super.key,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFF151A23),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.white54)),
          const SizedBox(height: 9),
          Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFFF0B90B),
            ),
          ),
        ],
      ),
    );
  }
}

class LiquidationCard extends StatelessWidget {
  const LiquidationCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF151A23),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'LİKİDASYON TAKİBİ',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Long likidasyon', style: TextStyle(color: Colors.white70)),
              Text('--', style: TextStyle(color: Color(0xFFF6465D))),
            ],
          ),
          SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Short likidasyon', style: TextStyle(color: Colors.white70)),
              Text('--', style: TextStyle(color: Color(0xFF00C087))),
            ],
          ),
        ],
      ),
    );
  }
}

class Disclaimer extends StatelessWidget {
  const Disclaimer({super.key});

  @override
  Widget build(BuildContext context) {
    return const Text(
      'Bilgilendirme: Bu uygulama eğitim ve piyasa analizi amacıyla hazırlanır. '
      'Yatırım tavsiyesi değildir ve otomatik işlem gerçekleştirmez.',
      textAlign: TextAlign.center,
      style: TextStyle(color: Colors.white38, fontSize: 11),
    );
  }
}
