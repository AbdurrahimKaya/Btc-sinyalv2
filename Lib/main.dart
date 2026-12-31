import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BtcSinyalApp());
}

const bg = Color(0xFF0B0E11);
const panel = Color(0xFF171B22);
const panel2 = Color(0xFF202630);
const muted = Color(0xFF8B949E);
const green = Color(0xFF0ECB81);
const red = Color(0xFFF6465D);
const yellow = Color(0xFFF0B90B);
const cyan = Color(0xFF3AA6B9);

class BtcSinyalApp extends StatelessWidget {
  const BtcSinyalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BTC Sinyal V2',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        colorScheme: const ColorScheme.dark(
          primary: yellow,
          surface: panel,
          secondary: green,
        ),
        useMaterial3: true,
      ),
      home: const Dashboard(),
    );
  }
}

class Candle {
  final int time;
  final double open, high, low, close, volume;
  Candle(this.time, this.open, this.high, this.low, this.close,
      [this.volume = 0]);

  factory Candle.fromKline(List<dynamic> k) => Candle(
        (k[0] as num).toInt(),
        double.parse(k[1].toString()),
        double.parse(k[2].toString()),
        double.parse(k[3].toString()),
        double.parse(k[4].toString()),
        double.tryParse(k[5].toString()) ?? 0,
      );
}

class Liquidation {
  final double price, usd;
  final bool sellSide;
  final int time;
  Liquidation(this.price, this.usd, this.sellSide, this.time);
}

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  final List<String> intervals = ['1m', '5m', '15m', '1h', '4h', '1d'];
  String interval = '5m';
  List<Candle> candles = [];
  final List<Liquidation> liquidations = [];
  WebSocketChannel? klineSocket, liquidationSocket;
  StreamSubscription? klineSub, liquidationSub;
  Timer? reconnectTimer;
  bool loading = true;
  String status = 'Bağlanıyor...';
  String? error;
  double lastPrice = 0;
  double change24 = 0;
  int requestToken = 0;

  @override
  void initState() {
    super.initState();
    loadMarket();
  }

  @override
  void dispose() {
    reconnectTimer?.cancel();
    klineSub?.cancel();
    liquidationSub?.cancel();
    klineSocket?.sink.close();
    liquidationSocket?.sink.close();
    super.dispose();
  }

  Future<void> loadMarket() async {
    final token = ++requestToken;
    reconnectTimer?.cancel();
    await klineSub?.cancel();
    await liquidationSub?.cancel();
    klineSocket?.sink.close();
    liquidationSocket?.sink.close();

    if (mounted) {
      setState(() {
        loading = candles.isEmpty;
        status = 'Veriler alınıyor...';
        error = null;
      });
    }

    try {
      final uri = Uri.parse(
          'https://fapi.binance.com/fapi/v1/klines?symbol=BTCUSDT&interval=$interval&limit=180');
      final response =
          await http.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw Exception('Binance HTTP ${response.statusCode}');
      }
      final data = jsonDecode(response.body) as List;
      final loaded = data.map((e) => Candle.fromKline(e as List)).toList();

      final tickerResponse = await http
          .get(Uri.parse(
              'https://fapi.binance.com/fapi/v1/ticker/24hr?symbol=BTCUSDT'))
          .timeout(const Duration(seconds: 12));
      double price = loaded.isNotEmpty ? loaded.last.close : 0;
      double change = 0;
      if (tickerResponse.statusCode == 200) {
        final ticker = jsonDecode(tickerResponse.body);
        price = double.tryParse(ticker['lastPrice'].toString()) ?? price;
        change = double.tryParse(ticker['priceChangePercent'].toString()) ?? 0;
      }
      if (!mounted || token != requestToken) return;
      setState(() {
        candles = loaded;
        lastPrice = price;
        change24 = change;
        loading = false;
        status = 'Canlı veri bağlantısı hazırlanıyor';
      });
      connectSockets();
    } catch (e) {
      if (!mounted || token != requestToken) return;
      setState(() {
        loading = false;
        error = e.toString();
        status = 'Bağlantı hatası';
      });
      scheduleReconnect();
    }
  }

  void connectSockets() {
    try {
      final streamUrl =
          'wss://fstream.binance.com/ws/btcusdt@kline_$interval';
      klineSocket = WebSocketChannel.connect(Uri.parse(streamUrl));
      klineSub = klineSocket!.stream.listen((message) {
        final json = jsonDecode(message);
        final k = json['k'];
        final c = Candle(
          (k['t'] as num).toInt(),
          double.parse(k['o'].toString()),
          double.parse(k['h'].toString()),
          double.parse(k['l'].toString()),
          double.parse(k['c'].toString()),
          double.tryParse(k['v'].toString()) ?? 0,
        );
        if (!mounted) return;
        setState(() {
          if (candles.isNotEmpty && candles.last.time == c.time) {
            candles[candles.length - 1] = c;
          } else {
            candles.add(c);
            if (candles.length > 220) candles.removeAt(0);
          }
          lastPrice = c.close;
          status = 'CANLI';
          error = null;
        });
      }, onError: (_) => scheduleReconnect(), onDone: scheduleReconnect);

      liquidationSocket = WebSocketChannel.connect(Uri.parse(
          'wss://fstream.binance.com/ws/btcusdt@forceOrder'));
      liquidationSub = liquidationSocket!.stream.listen((message) {
        final json = jsonDecode(message);
        final o = json['o'];
        final p = double.tryParse(
                (o['ap'] == '0' ? o['p'] : o['ap']).toString()) ??
            0;
        final q = double.tryParse(o['q'].toString()) ?? 0;
        if (p <= 0 || q <= 0 || !mounted) return;
        setState(() {
          liquidations.insert(
              0,
              Liquidation(p, p * q, o['S'] == 'SELL',
                  DateTime.now().millisecondsSinceEpoch));
          if (liquidations.length > 30) liquidations.removeLast();
        });
      }, onError: (_) {});
    } catch (e) {
      if (mounted) setState(() => status = 'WebSocket bağlantısı kurulamadı');
      scheduleReconnect();
    }
  }

  void scheduleReconnect() {
    if (!mounted || reconnectTimer?.isActive == true) return;
    setState(() => status = 'Bağlantı yenileniyor...');
    reconnectTimer = Timer(const Duration(seconds: 5), loadMarket);
  }

  List<double> closes() => candles.map((c) => c.close).toList();

  List<double> ema(List<double> values, int period) {
    if (values.isEmpty) return [];
    final k = 2 / (period + 1);
    final out = <double>[values.first];
    for (var i = 1; i < values.length; i++) {
      out.add(values[i] * k + out[i - 1] * (1 - k));
    }
    return out;
  }

  double rsi(List<double> values, int period) {
    if (values.length <= period) return 0;
    double gains = 0, losses = 0;
    for (var i = values.length - period; i < values.length; i++) {
      final diff = values[i] - values[i - 1];
      if (diff >= 0) {
        gains += diff;
      } else {
        losses -= diff;
      }
    }
    if (losses == 0) return 100;
    return 100 - 100 / (1 + gains / losses);
  }

  ({double macd, double signal, double hist}) macd(List<double> values) {
    if (values.length < 26) return (macd: 0, signal: 0, hist: 0);
    final a = ema(values, 12), b = ema(values, 26);
    final line = List.generate(values.length, (i) => a[i] - b[i]);
    final sig = ema(line, 9);
    return (macd: line.last, signal: sig.last, hist: line.last - sig.last);
  }

  ({double mid, double upper, double lower}) bands(List<double> values) {
    if (values.length < 20) {
      final p = values.isEmpty ? 0 : values.last;
      return (mid: p, upper: p, lower: p);
    }
    final sample = values.sublist(values.length - 20);
    final mean = sample.reduce((a, b) => a + b) / sample.length;
    final variance = sample
            .map((v) => math.pow(v - mean, 2))
            .reduce((a, b) => a + b) /
        sample.length;
    final sd = math.sqrt(variance);
    return (mid: mean, upper: mean + 2 * sd, lower: mean - 2 * sd);
  }

  String money(double value) {
    if (value >= 1000) {
      return value.toStringAsFixed(2).replaceAllMapped(
          RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
    }
    return value.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final values = closes();
    final e9 = ema(values, 9);
    final e21 = ema(values, 21);
    final rv = rsi(values, 14);
    final m = macd(values);
    final bb = bands(values);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: panel,
        titleSpacing: 16,
        title: const Row(children: [
          Icon(Icons.currency_bitcoin, color: yellow, size: 25),
          SizedBox(width: 7),
          Text('BTC/USDT', style: TextStyle(fontWeight: FontWeight.w800)),
          SizedBox(width: 7),
          Text('PERPETUAL',
              style: TextStyle(fontSize: 10, color: muted, letterSpacing: 1)),
        ]),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            onPressed: loadMarket,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: loading && candles.isEmpty
            ? const Center(child: CircularProgressIndicator(color: yellow))
            : RefreshIndicator(
                onRefresh: loadMarket,
                color: yellow,
                backgroundColor: panel,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 22),
                  children: [
                    _priceHeader(),
                    const SizedBox(height: 12),
                    _timeframes(),
                    const SizedBox(height: 10),
                    _chartCard(e9, e21, bb),
                    const SizedBox(height: 10),
                    _indicatorPanel(rv, m, e9, e21, bb),
                    const SizedBox(height: 10),
                    _liquidationPanel(),
                    const SizedBox(height: 10),
                    _statusPanel(),
                    const SizedBox(height: 12),
                    const Text(
                      'EĞİTİM AMAÇLI PİYASA GÖSTERİMİDİR. Veriler gecikebilir veya kesilebilir. '
                      'Göstergeler tek başına gelecekteki fiyat hareketini göstermez.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: muted, fontSize: 10, height: 1.5),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _priceHeader() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: panel,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('BTC / USDT', style: TextStyle(color: muted, fontSize: 12)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: status == 'CANLI'
                  ? green.withOpacity(.13)
                  : yellow.withOpacity(.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(children: [
              Icon(Icons.circle,
                  size: 7, color: status == 'CANLI' ? green : yellow),
              const SizedBox(width: 5),
              Text(status,
                  style: TextStyle(
                      color: status == 'CANLI' ? green : yellow,
                      fontSize: 10,
                      fontWeight: FontWeight.bold)),
            ]),
          )
        ]),
        const SizedBox(height: 8),
        Text(
          lastPrice == 0 ? '--' : '\$${money(lastPrice)}',
          style: const TextStyle(
              fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -.8),
        ),
        const SizedBox(height: 5),
        Row(children: [
          Icon(change24 >= 0 ? Icons.trending_up : Icons.trending_down,
              color: change24 >= 0 ? green : red, size: 17),
          const SizedBox(width: 4),
          Text(
            '${change24 >= 0 ? '+' : ''}${change24.toStringAsFixed(2)}%  24s',
            style: TextStyle(
                color: change24 >= 0 ? green : red,
                fontWeight: FontWeight.w700,
                fontSize: 12),
          ),
          const Spacer(),
          const Text('Binance Futures verisi',
              style: TextStyle(color: muted, fontSize: 10)),
        ]),
        if (error != null) ...[
          const SizedBox(height: 8),
          Text(error!, style: const TextStyle(color: red, fontSize: 11)),
        ]
      ]),
    );
  }

  Widget _timeframes() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
      decoration: BoxDecoration(
          color: panel, borderRadius: BorderRadius.circular(10)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: intervals.map((v) {
          final selected = interval == v;
          return InkWell(
            borderRadius: BorderRadius.circular(7),
            onTap: () {
              if (interval == v) return;
              setState(() {
                interval = v;
                candles = [];
                liquidations.clear();
              });
              loadMarket();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: selected ? yellow.withOpacity(.15) : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(v,
                  style: TextStyle(
                      color: selected ? yellow : muted,
                      fontWeight:
                          selected ? FontWeight.bold : FontWeight.normal,
                      fontSize: 12)),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _chartCard(List<double> e9, List<double> e21,
      ({double mid, double upper, double lower}) bb) {
    return Container(
      height: 365,
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
      decoration: BoxDecoration(
          color: panel, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Row(children: [
            Text('FİYAT GRAFİĞİ',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
            Spacer(),
            Text('EMA 9', style: TextStyle(color: yellow, fontSize: 10)),
            SizedBox(width: 9),
            Text('EMA 21', style: TextStyle(color: cyan, fontSize: 10)),
          ]),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: candles.length < 2
              ? const Center(
                  child: Text('Grafik verisi bekleniyor...',
                      style: TextStyle(color: muted)))
              : CustomPaint(
                  painter: CandleChartPainter(
                      candles: candles,
                      ema9: e9,
                      ema21: e21,
                      bands: bb,
                      liquidations: liquidations),
                  child: const SizedBox.expand(),
                ),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 5, left: 5, right: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Geçmiş', style: TextStyle(color: muted, fontSize: 9)),
              Text('Canlı', style: TextStyle(color: muted, fontSize: 9)),
            ],
          ),
        )
      ]),
    );
  }

  Widget _indicatorPanel(
      double rv,
      ({double macd, double signal, double hist}) m,
      List<double> e9,
      List<double> e21,
      ({double mid, double upper, double lower}) bb) {
    String rsiState = rv >= 70
        ? 'Yüksek bölge'
        : rv <= 30
            ? 'Düşük bölge'
            : 'Orta bölge';
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
          color: panel, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('TEKNİK GÖSTERGELER',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
              child: _metric('RSI (14)', rv.toStringAsFixed(1), rsiState,
                  rv >= 70 || rv <= 30 ? yellow : green)),
          Expanded(
              child: _metric('MACD', m.macd.toStringAsFixed(2),
                  m.hist >= 0 ? 'Histogram +' : 'Histogram −',
                  m.hist >= 0 ? green : red)),
        ]),
        const Divider(color: panel2, height: 22),
        Row(children: [
          Expanded(
              child: _metric(
                  'EMA 9',
                  e9.isEmpty ? '--' : money(e9.last),
                  'Kısa dönem',
                  yellow)),
          Expanded(
              child: _metric(
                  'EMA 21',
                  e21.isEmpty ? '--' : money(e21.last),
                  'Orta dönem',
                  cyan)),
        ]),
        const Divider(color: panel2, height: 22),
        Row(children: [
          Expanded(
              child: _metric('BB ÜST', money(bb.upper), 'Bollinger', muted)),
          Expanded(
              child: _metric('BB ORTA', money(bb.mid), 'Bollinger', muted)),
          Expanded(
              child: _metric('BB ALT', money(bb.lower), 'Bollinger', muted)),
        ]),
      ]),
    );
  }

  Widget _metric(String title, String value, String note, Color color) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: muted, fontSize: 10)),
      const SizedBox(height: 5),
      Text(value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              color: color, fontWeight: FontWeight.bold, fontSize: 15)),
      const SizedBox(height: 3),
      Text(note, style: const TextStyle(color: muted, fontSize: 9)),
    ]);
  }

  Widget _liquidationPanel() {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
          color: panel, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('SON LİKİDASYON AKIŞI',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
          const Spacer(),
          const Icon(Icons.bolt, color: yellow, size: 15),
          Text(' ${liquidations.length} olay',
              style: const TextStyle(color: muted, fontSize: 10)),
        ]),
        const SizedBox(height: 8),
        if (liquidations.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 13),
            child: Text('Henüz yeni likidasyon olayı alınmadı.',
                style: TextStyle(color: muted, fontSize: 11)),
          )
        else
          ...liquidations.take(5).map((l) {
            final color = l.sellSide ? red : green;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Container(
                    width: 6,
                    height: 6,
                    decoration:
                        BoxDecoration(color: color, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Text(l.sellSide ? 'SELL' : 'BUY',
                    style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                        fontSize: 10)),
                const SizedBox(width: 10),
                Expanded(
                    child: Text('\$${money(l.price)}',
                        style: const TextStyle(fontSize: 11))),
                Text('\$${money(l.usd)}',
                    style: const TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.w600,
                        fontSize: 11)),
              ]),
            );
          }),
        const SizedBox(height: 4),
        const Text(
          'Likidasyon akışı, Binance tarafından yayımlanan gerçekleşmiş zorunlu kapatma olaylarını gösterir; tek başına yön göstergesi değildir.',
          style: TextStyle(color: muted, fontSize: 9, height: 1.4),
        ),
      ]),
    );
  }

  Widget _statusPanel() {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
          color: panel, borderRadius: BorderRadius.circular(14)),
      child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline, color: yellow, size: 18),
        SizedBox(width: 9),
        Expanded(
          child: Text(
            'Göstergeler geçmiş fiyat verilerinden hesaplanır. Veri sağlayıcı kesintileri, gecikmeler ve piyasa oynaklığı sonuçları etkileyebilir. Bu ekran alım-satım talimatı üretmez.',
            style: TextStyle(color: muted, fontSize: 10, height: 1.5),
          ),
        )
      ]),
    );
  }
}

class CandleChartPainter extends CustomPainter {
  final List<Candle> candles;
  final List<double> ema9, ema21;
  final ({double mid, double upper, double lower}) bands;
  final List<Liquidation> liquidations;

  CandleChartPainter({
    required this.candles,
    required this.ema9,
    required this.ema21,
    required this.bands,
    required this.liquidations,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (candles.length < 2 || size.width <= 0 || size.height <= 0) return;
    const rightAxis = 62.0;
    const bottomAxis = 18.0;
    const leftPad = 3.0;
    final plot = Rect.fromLTWH(
        leftPad, 4, size.width - rightAxis - leftPad, size.height - bottomAxis - 4);
    final visible = candles.length > 75
        ? candles.sublist(candles.length - 75)
        : candles;
    final startIndex = candles.length - visible.length;
    double hi = visible.map((e) => e.high).reduce((a, b) => math.max(a, b).toDouble());
    double lo = visible.map((e) => e.low).reduce((a, b) => math.min(a, b).toDouble());
    for (final v in [bands.upper, bands.lower]) {
      if (v > 0) {
        hi = math.max(hi, v).toDouble();
        lo = math.min(lo, v).toDouble();
      }
    }
    final range = (hi - lo).abs();
    if (range == 0) return;
    hi += range * .08;
    lo -= range * .08;
    double y(double p) => plot.top + (hi - p) / (hi - lo) * plot.height;
    final gridPaint = Paint()
      ..color = const Color(0xFF2B3139)
      ..strokeWidth = .7;
    final textStyle = const TextStyle(color: muted, fontSize: 9);
    for (var i = 0; i <= 5; i++) {
      final yy = plot.top + plot.height * i / 5;
      canvas.drawLine(Offset(plot.left, yy), Offset(plot.right, yy), gridPaint);
      final price = hi - (hi - lo) * i / 5;
      final tp = TextPainter(
          text: TextSpan(text: price.toStringAsFixed(0), style: textStyle),
          textDirection: TextDirection.ltr)
        ..layout(maxWidth: rightAxis - 4);
      tp.paint(canvas, Offset(plot.right + 4, yy - 5));
    }
    final step = plot.width / visible.length;
    final bodyWidth = math.max(2.0, step * .62).toDouble();
    for (var i = 0; i < visible.length; i++) {
      final c = visible[i];
      final x = plot.left + step * (i + .5);
      final color = c.close >= c.open ? green : red;
      final p = Paint()
        ..color = color
        ..strokeWidth = 1;
      canvas.drawLine(Offset(x, y(c.high)), Offset(x, y(c.low)), p);
      final top = y(math.max(c.open, c.close).toDouble());
      final bottom = y(math.min(c.open, c.close).toDouble());
      final rect = Rect.fromLTRB(
          x - bodyWidth / 2, top, x + bodyWidth / 2, math.max(top + 1, bottom));
      canvas.drawRect(rect, Paint()..color = color);
    }

    void drawLine(List<double> values, Color color, {double width = 1.2}) {
      final path = Path();
      var started = false;
      for (var i = startIndex; i < candles.length; i++) {
        if (i >= values.length) continue;
        final x = plot.left + step * (i - startIndex + .5);
        final yy = y(values[i]);
        if (!started) {
          path.moveTo(x, yy);
          started = true;
        } else {
          path.lineTo(x, yy);
        }
      }
      canvas.drawPath(
          path,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = width);
    }

    drawLine(ema9, yellow);
    drawLine(ema21, cyan);

    for (final l in liquidations.take(15)) {
      if (l.price < lo || l.price > hi) continue;
      final yy = y(l.price);
      canvas.drawLine(
          Offset(plot.left, yy),
          Offset(plot.right, yy),
          Paint()
            ..color = (l.sellSide ? red : green).withOpacity(.22)
            ..strokeWidth = 1);
    }

    final last = visible.last;
    final currentY = y(last.close);
    final currentPaint = Paint()
      ..color = yellow
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(plot.left, currentY),
        Offset(plot.right, currentY), currentPaint);
    final label = TextPainter(
        text: TextSpan(
            text: last.close.toStringAsFixed(0),
            style: const TextStyle(
                color: bg, fontSize: 9, fontWeight: FontWeight.bold)),
        textDirection: TextDirection.ltr)
      ..layout();
    final labelRect = Rect.fromLTWH(
        plot.right + 2, currentY - 8, rightAxis - 4, 16);
    canvas.drawRRect(
        RRect.fromRectAndRadius(labelRect, const Radius.circular(3)),
        Paint()..color = yellow);
    label.paint(
        canvas,
        Offset(labelRect.center.dx - label.width / 2,
            labelRect.center.dy - label.height / 2));

    for (var i = 0; i < 3; i++) {
      final x = plot.left + plot.width * i / 2;
      canvas.drawLine(Offset(x, plot.bottom), Offset(x, plot.bottom + 3),
          Paint()..color = muted);
    }
  }

  @override
  bool shouldRepaint(covariant CandleChartPainter oldDelegate) => true;
}
