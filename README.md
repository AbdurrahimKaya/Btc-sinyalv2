# BTC Sinyal V2

Binance Futures public market data üzerinden çalışan, eğitim amaçlı ve işlem gerçekleştirmeyen BTC/USDT analiz ekranı.

## Özellikler
- Binance Futures BTCUSDT mum verileri ve WebSocket canlı güncelleme
- 1m, 5m, 15m, 1h, 4h, 1d zaman dilimleri
- Mum grafiği, fiyat ölçeği, EMA 9 ve EMA 21
- RSI 14, MACD, Bollinger Bands hesaplamaları
- Binance forceOrder akışından son likidasyon olayları
- Bağlantı hatası gösterimi ve yeniden bağlanma denemesi
- Premium koyu arayüz

## GitHub Actions ile APK
1. Bu klasördeki dosyaları GitHub deposunun kök dizinine yükle.
2. `main` dalına gönder.
3. GitHub deposunda **Actions** sekmesini aç.
4. **Build BTC Sinyal V2 APK** iş akışını seç ve çalıştır.
5. Tamamlandığında workflow sayfasının Artifacts bölümünden `btc-sinyal-v2-apk` dosyasını indir.

## Yerel derleme
```bash
flutter pub get
flutter run
flutter build apk --release
```

## Veri ve kullanım notu
Uygulama Binance'in herkese açık Futures piyasa veri uç noktalarını kullanır. API erişimi, ağ bağlantısı ve Binance hizmet durumu nedeniyle veriler kesilebilir veya gecikebilir. Uygulama emir göndermez, hesap bağlantısı kurmaz ve alım-satım talimatı üretmez.
