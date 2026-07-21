# Akıllı Bebek Takip ve Aile Asistanı — Teknik Mimari ve Gereksinimler Dokümanı

**Versiyon:** 1.0
**Tarih:** Temmuz 2026

---

## 1. Proje Özeti

Akıllı Bebek Takip ve Aile Asistanı, ebeveynlerin bebeklerinin uyku, beslenme, alt değiştirme ve büyüme/sağlık verilerini kaydetmesini, bu verileri eşler ve genişletilmiş aile üyeleri (bakıcı, büyükanne/büyükbaba) arasında gerçek zamanlı senkronize etmesini ve yapay zeka destekli içgörülerle (uyku tahmini, büyüme sıçraması bildirimleri) desteklenmesini sağlayan bir mobil uygulamadır.

Uygulama iki katmanlı bir gelir modeliyle tasarlanmıştır:

| Katman | Kapsam |
|---|---|
| **Ücretsiz** | Temel günlük takip, anne+baba senkronu, ergonomik UI (tek elle kullanım, dark mode, widget'lar) |
| **Premium** | Genişletilmiş aile + rol yönetimi, AI içgörüleri, PDF doktor raporu, akıllı saat entegrasyonu |

---

## 2. Sistem Mimarisi

Uygulama üç katmanlı bir mimari üzerine kurulacaktır:

### 2.1 İstemci Katmanı
- **Flutter mobil uygulama** (iOS + Android, tek kod tabanı)
- **Yerel veritabanı:** Drift (SQLite üzerine tip-güvenli ORM), offline-first çalışma prensibi — uygulama internetsiz tam işlevsel olmalı
- Reactive stream yapısı (Drift'in `watch()` sorguları) sayesinde ana ekran widget'ları ve kilit ekranı verileri canlı güncellenir

### 2.2 Bulut Backend Katmanı
- **Kimlik doğrulama + gerçek zamanlı senkron:** Aile üyeleri arası anlık veri paylaşımı
- **Sunucu taraflı fonksiyonlar:** AI içgörü motoru (kural tabanlı analiz) ve PDF rapor üretici

### 2.3 Harici Entegrasyonlar
- **Akıllı saat:** Apple Watch (watchOS) ve WearOS üzerinden telefon açmadan kayıt başlatma/bitirme
- **Doktor paylaşımı:** Üretilen PDF raporunun WhatsApp üzerinden tek tıkla gönderimi

### 2.4 Veri Akışı Mantığı
1. Ebeveyn cihazda bir kayıt girer (örn. uyku başlangıcı) → önce yerel veritabanına yazılır (anlık UI tepkisi için)
2. Arka planda bulut backend'e senkronize edilir
3. Backend, değişikliği aynı aileye bağlı diğer cihazlara (eş, bakıcı) gerçek zamanlı olarak iletir
4. Bağlantı yoksa değişiklik kuyruğa alınır, bağlantı gelince otomatik senkronize olur

---

## 3. Teknoloji Yığını ve Backend Seçimi

### 3.1 Karşılaştırma: Firebase vs Supabase

| Kriter | Firebase (Firestore) | Supabase (Postgres) |
|---|---|---|
| Veri modeli | Doküman tabanlı (NoSQL) | İlişkisel (SQL) |
| Flutter entegrasyon olgunluğu | Çok yüksek, resmi paketler çok gelişmiş | İyi, community paketleri güçlü |
| Gerçek zamanlı senkron | Yerleşik, çok olgun | Yerleşik (Realtime), Postgres replication üzerinden |
| Yetkilendirme (RLS) | Firestore Security Rules (kod tabanlı) | Postgres Row-Level Security (SQL tabanlı, daha esnek) |
| Yapılandırılmış veri uygunluğu | Orta (ilişkisel sorgular zayıf) | Yüksek (WHO persentil, aşı takvimi gibi ilişkisel veriler için ideal) |
| Self-host / açık kaynak | Hayır | Evet |
| Cloud Functions dili | JavaScript/TypeScript, Python | Deno/TypeScript (Edge Functions) |

**Öneri:** Bu projede büyüme ölçümleri, aşı takvimi, ilaç kayıtları gibi **ilişkisel ve yapılandırılmış veri** ağırlıklı olduğu için **Supabase (Postgres)** öneriyoruz. Ayrıca Row-Level Security ile "bakıcı sadece günlük veri girsin, geçmiş sağlık kayıtlarını görmesin" gibi ince taneli yetkilendirme SQL politikalarıyla temiz şekilde ifade edilebilir.

Firebase'in Flutter ekosistemindeki daha uzun süredir olgunlaşmış paket desteği bir alternatif olarak göz önünde bulundurulabilir; nihai karar ekip tercihine bağlıdır.

### 3.2 Genel Yığın

| Katman | Teknoloji |
|---|---|
| Mobil istemci | Flutter (Dart) |
| Yerel veritabanı | Drift (SQLite) |
| State management | Riverpod |
| Backend / senkron | Supabase (Postgres + Realtime + Auth) |
| Sunucu fonksiyonları | Supabase Edge Functions (Deno/TypeScript) |
| PDF üretimi | Edge Function + PDF kütüphanesi (örn. `pdf-lib` veya sunucu tarafı HTML→PDF) |
| Bildirimler | Firebase Cloud Messaging (push bildirimleri için, backend seçiminden bağımsız kullanılabilir) |
| Akıllı saat | watchOS (Swift/WatchConnectivity) + Wear OS (Kotlin/Health Services), Flutter tarafında platform channel köprüsü |

---

## 4. Fonksiyonel Gereksinimler

### 4.1 Modül 1 — Temel Günlük Takip (Ücretsiz, Sınırsız)
- Uyku: Başlat/durdur kronometresi + geçmişe dönük manuel giriş
- Beslenme: Emzirme sağ/sol meme sayacı + son kalınan meme bilgisi; biberon için ml bazlı kayıt
- Alt değiştirme: Islak/kirli/ikisi seçeneği + serbest metin not alanı
- Büyüme ve sağlık: Boy/kilo/baş çevresi → WHO persentil eğrisi görselleştirme; ateş/ilaç/aşı günlüğü

### 4.2 Modül 2 — Aile Senkronizasyonu ve Rol Yönetimi
- Anne+baba eşleştirmesi: Davet kodu/QR ile aile hesabı oluşturma, iki cihaz arası sıfır gecikmeli senkron (Ücretsiz)
- 3. kişi ve ötesi (Premium): Bakıcı/büyükanne/büyükbaba ekleme
- Kısıtlı yetkilendirme (Premium): Rol bazlı erişim — bakıcı yalnızca günlük veri girebilir, geçmiş sağlık kayıtları ve özel notlar gizlenir (Postgres RLS ile uygulanır)

### 4.3 Modül 3 — Yapay Zeka ve Akıllı İçgörüler (Premium)
- Tahminleyici uyku pencereleri: Geçmiş uyku ritmine dayalı istatistiksel tahmin (rolling average / pattern matching) + alarm
- Ağlama ve gaz analitiği: Son 24 saatte kaydedilen gıda etiketleri ile huzursuzluk zaman damgalarının kural tabanlı eşleştirmesi
- Büyüme sıçraması bildirimleri: Bebeğin yaşına göre bilinen "leap" haftalarına dayalı önceden haber verme

> Not: MVP aşamasında bu modül klasik ML modeli değil, kural tabanlı + istatistiksel yöntemlerle uygulanabilir; veri biriktikçe daha gelişmiş modellere evrilebilir.

### 4.4 Modül 4 — Doktor ve İletişim Raporlama (Premium)
- Seçilen tarih aralığındaki uyku/beslenme/alt/ateş verilerinin sunucu taraflı PDF rapor motoru ile profesyonel formatta üretilmesi
- Üretilen raporun tek tıkla WhatsApp paylaşım linkine yönlendirilmesi

### 4.5 Modül 5 — Ergonomi ve Kullanıcı Deneyimi
- Tek elle kullanım: Ekranın alt kısmında başparmakla erişilebilir büyük "Quick Action" butonları (Ücretsiz)
- Tam karanlık mod (Ücretsiz)
- Ana ekran ve kilit ekranı widget'ları: "Son beslenmeden bu yana geçen süre" canlı gösterimi (Ücretsiz)
- Akıllı saat entegrasyonu: Telefonu açmadan kayıt başlatma/bitirme (Premium)

---

## 5. Non-Fonksiyonel Gereksinimler

- **Senkron gecikmesi:** Aile üyeleri arası <1 saniye hedeflenir
- **Offline dayanıklılık:** Uygulama tamamen internetsiz kullanılabilmeli; çakışan kayıtlar zaman damgalı "son yazan kazanır" stratejisiyle veya alan bazlı birleştirme ile çözülmeli
- **Veri gizliliği ve güvenlik:** Bebek sağlık verisi hassas kişisel veri sınıfına girer — KVKK/GDPR uyumlu saklama, aktarımda ve durağan halde şifreleme, rol bazlı erişim kontrolü (RLS)
- **Performans:** Yerel veritabanı sorguları ana thread'i bloklamamalı (Drift'in async/stream API'si ile sağlanır)
- **Ölçeklenebilirlik:** Aile başına veri hacmi düşük, ancak kullanıcı sayısı arttıkça yatay ölçekleme gerekebilir — serverless backend bunu doğal olarak karşılar

---

## 6. Veritabanı Şeması (Özet Varlık-İlişki Modeli)

```
users
├── id (uuid, PK)
├── email
├── display_name
└── created_at

families
├── id (uuid, PK)
├── name
└── created_at

family_members
├── id (uuid, PK)
├── family_id (FK → families.id)
├── user_id (FK → users.id)
├── role (enum: parent | caregiver | grandparent)
└── permissions (jsonb: hangi veri kategorilerine erişebileceği)

babies
├── id (uuid, PK)
├── family_id (FK → families.id)
├── name
├── birth_date
└── gender

sleep_logs
├── id (uuid, PK)
├── baby_id (FK → babies.id)
├── started_at
├── ended_at
└── created_by (FK → users.id)

feed_logs
├── id (uuid, PK)
├── baby_id (FK → babies.id)
├── type (enum: breast_left | breast_right | bottle)
├── amount_ml (nullable, biberon için)
├── occurred_at
└── created_by (FK → users.id)

diaper_logs
├── id (uuid, PK)
├── baby_id (FK → babies.id)
├── type (enum: wet | dirty | both)
├── note (nullable, serbest metin)
├── occurred_at
└── created_by (FK → users.id)

growth_measurements
├── id (uuid, PK)
├── baby_id (FK → babies.id)
├── height_cm, weight_kg, head_circumference_cm
└── measured_at

health_logs
├── id (uuid, PK)
├── baby_id (FK → babies.id)
├── type (enum: fever | medication | vaccine)
├── details (jsonb)
└── occurred_at
```

**Row-Level Security mantığı (Supabase/Postgres):**
- `family_members.role = 'caregiver'` olan kullanıcılar için `health_logs` tablosuna `SELECT` politikası kapalı, yalnızca kendi oluşturdukları günlük kayıt tablolarına (`sleep_logs`, `feed_logs`, `diaper_logs`) `INSERT`/`SELECT` izni verilir.
- `role = 'parent'` tüm tablolara tam erişime sahiptir.

---

## 7. Flutter Proje Yapısı ve State Management

### 7.1 State Management: Riverpod
Riverpod önerilir çünkü:
- Test edilebilirlik ve bağımlılık enjeksiyonu açısından güçlü
- Drift'in reactive stream'leriyle (`StreamProvider`) doğal entegrasyon
- Aile/rol bazlı koşullu UI mantığı için (örn. bakıcı görünümünde belirli sekmelerin gizlenmesi) provider override mekanizması uygun

### 7.2 Önerilen Klasör Yapısı

```
lib/
├── main.dart
├── core/
│   ├── theme/            # Dark mode dahil tema tanımları
│   ├── constants/
│   └── utils/
├── data/
│   ├── local/            # Drift veritabanı, tablo tanımları
│   ├── remote/           # Supabase client, API servisleri
│   └── repositories/     # Yerel + uzak veri kaynaklarını birleştiren repository katmanı
├── domain/
│   ├── models/           # Baby, SleepLog, FeedLog, vb. entity sınıfları
│   └── providers/        # Riverpod provider tanımları
├── features/
│   ├── sleep_tracking/
│   ├── feeding_tracking/
│   ├── diaper_tracking/
│   ├── growth_health/
│   ├── family_sync/
│   ├── ai_insights/       # Premium
│   ├── doctor_report/     # Premium
│   └── settings/
└── widgets_home_screen/   # Ana ekran/kilit ekranı widget entegrasyon kodu (platform-specific)
```

---

## 8. MVP Yol Haritası

**Faz 1 (MVP — Ücretsiz katman):**
1. Kullanıcı kaydı + aile oluşturma/eşleştirme
2. Uyku, beslenme, alt değiştirme, büyüme/sağlık CRUD
3. Offline-first + gerçek zamanlı senkron (anne+baba)
4. WHO persentil eğrisi görselleştirme
5. Ana ekran widget'ı, dark mode, tek elle kullanım UI

**Faz 2 (Premium — Aile genişletme ve raporlama):**
1. Bakıcı/büyükanne ekleme + rol bazlı yetkilendirme (RLS)
2. PDF rapor motoru + WhatsApp paylaşımı

**Faz 3 (Premium — AI ve giyilebilir entegrasyon):**
1. Tahminleyici uyku pencereleri
2. Ağlama/gaz analitiği
3. Growth leap bildirimleri
4. Apple Watch / WearOS entegrasyonu

---

## 9. Sonraki Adımlar

- Supabase projesinin kurulumu ve şema migration dosyalarının yazılması
- Flutter projesinin `melos` veya standart tek-paket yapısıyla iskeletinin oluşturulması
- Riverpod + Drift entegrasyonunun temel bir "uyku takibi" akışıyla uçtan uca prototiplenmesi
