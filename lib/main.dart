import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_ui_localizations/firebase_ui_localizations.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';

import 'core/audio/audio_service.dart';
import 'core/localization/app_localizations.dart';
import 'core/routing/app_router.dart';
import 'core/theme/theme_provider.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  AssetManifest.loadFromAssetBundle(rootBundle).then((manifest) {
    for (final asset in manifest.listAssets()) {
      if (asset.startsWith('assets/')) {
        rootBundle.load(asset);
      }
    }
  });

  // Firebase is configured for the Web app registered in the Firebase project.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (error, stackTrace) {
    debugPrint('Firebase initialization failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  // Initialize persistent preferences
  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const SuperWeberApp(),
    ),
  );
}

class SuperWeberApp extends ConsumerWidget {
  const SuperWeberApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(audioCoordinatorProvider);
    final themeState = ref.watch(themeProvider);
    final themeNotifier = ref.read(themeProvider.notifier);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Weber vs Mundo',
      debugShowCheckedModeBanner: false,
      theme: themeNotifier.lightTheme,
      darkTheme: themeNotifier.darkTheme,
      themeMode: themeState.themeMode,
      locale: themeState.locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        _FallbackDelegate<FirebaseUILocalizations>(
          FirebaseUILocalizations.delegate,
          Locale('en'),
        ),
        _FallbackDelegate<MaterialLocalizations>(
          GlobalMaterialLocalizations.delegate,
          Locale('id'),
        ),
        _FallbackDelegate<WidgetsLocalizations>(
          GlobalWidgetsLocalizations.delegate,
          Locale('id'),
        ),
        _FallbackDelegate<CupertinoLocalizations>(
          GlobalCupertinoLocalizations.delegate,
          Locale('id'),
        ),
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
      // Inject font-size scale via MediaQuery so every Text widget respects it.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(themeState.fontSizeScale),
          ),
          child: child!,
        );
      },
    );
  }
}

class _FallbackDelegate<T> extends LocalizationsDelegate<T> {
  final LocalizationsDelegate<T> inner;
  final Locale fallbackLocale;

  const _FallbackDelegate(this.inner, this.fallbackLocale);

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<T> load(Locale locale) {
    final target = inner.isSupported(locale) ? locale : fallbackLocale;
    return inner.load(target);
  }

  @override
  bool shouldReload(_FallbackDelegate<T> old) => false;
}
