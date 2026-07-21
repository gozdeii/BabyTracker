import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase.
  // Note: Replace these with your actual Supabase project credentials.
  // In production, load these from environment variables or a config file.
  try {
    await Supabase.initialize(
      url: 'https://placeholder-project.supabase.co',
      publishableKey: 'placeholder-anon-key-1234567890abcdef',
    );
  } catch (e) {
    // Catch initialization errors in development if credentials are placeholders
    debugPrint('Supabase initialization bypassed or failed (expected with placeholder credentials): $e');
  }

  runApp(
    // Wrap the entire application in a ProviderScope to enable Riverpod state management.
    const ProviderScope(
      child: BabyTrackerApp(),
    ),
  );
}

class BabyTrackerApp extends StatelessWidget {
  const BabyTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Akıllı Bebek Takibi',
      debugShowCheckedModeBanner: false,
      // Premium Dark Mode Design System
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0F172A), // Slate 900
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF6366F1), // Indigo 500
          brightness: Brightness.dark,
          primary: const Color(0xFF818CF8), // Indigo 400
          secondary: const Color(0xFF34D399), // Emerald 400
          surface: const Color(0xFF1E293B), // Slate 800
        ),
        cardTheme: const CardThemeData(
          color: Color(0xFF1E293B), // Slate 800
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
        ),
        textTheme: const TextTheme(
          headlineMedium: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.5,
            color: Colors.white,
          ),
          titleMedium: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Color(0xFF94A3B8), // Slate 400
          ),
        ),
      ),
      home: const DashboardScreen(),
    );
  }
}

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'BabyTracker',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Akıllı Bebek Takip & Aile Asistanı',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const CircleAvatar(
                    radius: 24,
                    backgroundColor: Color(0xFF312E81), // Deep Indigo
                    child: Icon(Icons.baby_changing_station, color: Color(0xFF818CF8)),
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // Status Card (Supabase & Drift Status)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.cloud_done_outlined, color: Theme.of(context).colorScheme.primary),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Supabase Bağlantısı',
                              style: TextStyle(fontWeight: FontWeight.w500),
                            ),
                          ),
                          const Text(
                            'Hazır (Mock)',
                            style: TextStyle(
                              color: Color(0xFF34D399),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 24, color: Color(0xFF334155)),
                      Row(
                        children: [
                          Icon(Icons.storage_rounded, color: Theme.of(context).colorScheme.secondary),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Drift SQLite Veritabanı',
                              style: TextStyle(fontWeight: FontWeight.w500),
                            ),
                          ),
                          const Text(
                            'Aktif',
                            style: TextStyle(
                              color: Color(0xFF34D399),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),

              Text(
                'Günlük Takip Modülleri',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontSize: 18,
                    ),
              ),
              const SizedBox(height: 16),

              // Modules Grid
              Expanded(
                child: GridView.count(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 1.1,
                  children: [
                    _buildModuleCard(
                      context: context,
                      title: 'Uyku Takibi',
                      subtitle: 'Son uyku: --',
                      icon: Icons.single_bed_rounded,
                      color: const Color(0xFF818CF8), // Indigo
                    ),
                    _buildModuleCard(
                      context: context,
                      title: 'Beslenme',
                      subtitle: 'Son beslenme: --',
                      icon: Icons.restaurant_rounded,
                      color: const Color(0xFFF59E0B), // Amber
                    ),
                    _buildModuleCard(
                      context: context,
                      title: 'Alt Değiştirme',
                      subtitle: 'Son bez: --',
                      icon: Icons.baby_changing_station,
                      color: const Color(0xFF10B981), // Emerald
                    ),
                    _buildModuleCard(
                      context: context,
                      title: 'Sağlık & Büyüme',
                      subtitle: 'Boy & Kilo eğrisi',
                      icon: Icons.favorite_rounded,
                      color: const Color(0xFFEF4444), // Red
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModuleCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      child: InkWell(
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('$title modülü yakında eklenecek!'),
              backgroundColor: const Color(0xFF1E293B),
            ),
          );
        },
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
