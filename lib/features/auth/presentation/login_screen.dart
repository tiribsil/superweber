import 'package:firebase_ui_auth/firebase_ui_auth.dart' as fb_auth;
import 'dart:math' as math;
import 'package:firebase_ui_oauth_google/firebase_ui_oauth_google.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';

import '../../../core/audio/sound_controller.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/theme_provider.dart';
import '../../game/domain/models/difficulty_level.dart';
import '../../records/data/firestore_service.dart';

class _LanguageOption {
  final String code;
  final String flag;
  final String name;
  const _LanguageOption(this.code, this.flag, this.name);
}

class LoginScreen extends ConsumerWidget {
  const LoginScreen({super.key});

  static const String weberShadowAsset = 'assets/weber_sombra.png';
  static const String borboletasAsset = 'assets/borboletas.png';
  static const String titleAsset = 'assets/title.png';
  static const String googleClientId =
      '744416865405-ivq2j65iqksmhhofe225r1smdnvg8c5h.apps.googleusercontent.com';

  static const List<_LanguageOption> _supportedLanguages = [
    _LanguageOption('ar', '🇸🇦', 'العربية'),
    _LanguageOption('bn', '🇧🇩', 'বাংলা'),
    _LanguageOption('zh', '🇨🇳', '中文 (普通话)'),
    _LanguageOption('de', '🇩🇪', 'Deutsch'),
    _LanguageOption('en', '🇺🇸', 'English'),
    _LanguageOption('fil', '🇵🇭', 'Filipino'),
    _LanguageOption('fr', '🇫🇷', 'Français'),
    _LanguageOption('hi', '🇮🇳', 'हिन्दी'),
    _LanguageOption('id', '🇮🇩', 'Bahasa Indonesia'),
    _LanguageOption('it', '🇮🇹', 'Italiano'),
    _LanguageOption('jv', '🇮🇩', 'Basa Jawa'),
    _LanguageOption('ja', '🇯🇵', '日本語'),
    _LanguageOption('ko', '🇰🇷', '한국어'),
    _LanguageOption('ml', '🇮🇳', 'മലയാളം'),
    _LanguageOption('pa', '🇵🇰', 'ਪੰਜਾਬੀ'),
    _LanguageOption('pl', '🇵🇱', 'Polski'),
    _LanguageOption('pt', '🇧🇷', 'Português'),
    _LanguageOption('ru', '🇷🇺', 'Русский'),
    _LanguageOption('es', '🇪🇸', 'Español'),
    _LanguageOption('ta', '🇮🇳', 'தமிழ்'),
    _LanguageOption('tr', '🇹🇷', 'Türkçe'),
    _LanguageOption('ur', '🇵🇰', 'اردو'),
    _LanguageOption('vi', '🇻🇳', 'Tiếng Việt'),
  ];

  static _LanguageOption _currentLanguageOption(String code) {
    return _supportedLanguages.firstWhere(
      (opt) => opt.code == code,
      orElse: () => const _LanguageOption('en', '🇺🇸', 'English'),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final themeState = ref.watch(themeProvider);
    final soundEnabled = ref.watch(soundControllerProvider);
    final soundNotifier = ref.read(soundControllerProvider.notifier);
    final l10n = AppLocalizations.of(context)!;
    final screenSize = MediaQuery.sizeOf(context);
    
    // Robust mobile detection (covers all portrait mobile devices & viewports < 900px)
    final isMobile = screenSize.width < 900 || screenSize.width < screenSize.height;
    final scale = isMobile
    ? 1.0
    : math.min(screenSize.height / 1080.0, screenSize.width / 1920.0).clamp(0.5, 1.2);

    final emailProvider = fb_auth.EmailAuthProvider();
    final googleProvider = GoogleProvider(clientId: googleClientId);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? theme.colorScheme.surface : const Color.fromARGB(255, 156, 170, 250),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Butterfly: 
          Positioned(
            top: 0,
            bottom: 0,
            left: isMobile ? 0 : screenSize.width * 0.42,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: Transform.scale(
                  scale: 1.5,
                  child: Opacity(
                    opacity: 0.85,
                    child: Image.asset(
                      borboletasAsset,
                      fit: BoxFit.contain,
                      alignment: Alignment.center,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 2. Weber Shadow: Bottom-center on mobile, bottom-left on web
          Positioned(
            left: 0,
            right: isMobile ? 0 : null,
            bottom: 0,
            width: isMobile ? null : screenSize.width * 0.42,
            height: screenSize.height * (isMobile ? 0.55 : 0.75),
            child: IgnorePointer(
              child: Image.asset(
                weberShadowAsset,
                fit: BoxFit.contain,
                alignment: isMobile ? Alignment.bottomCenter : Alignment.bottomLeft,
              ),
            ),
          ),

          // 3. Top Header: Title Image (color-inverted in dark mode)
          Positioned(
            top: isMobile ? 16 : 36 * scale,
            left: 12,
            right: 12,
            child: SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isMobile
                        ? screenSize.width * 0.95
                        : math.min(1360 * scale, screenSize.width * 0.95),
                    maxHeight: isMobile ? 200 : 340 * scale,
                  ),
                  child: Builder(
                    builder: (context) {
                      final titleImage = Image.asset(
                        titleAsset,
                        fit: BoxFit.contain,
                        semanticLabel: l10n.appTitle,
                      );
                      if (!isDark) return titleImage;
                      return ColorFiltered(
                        colorFilter: const ColorFilter.matrix([
                          -1, 0, 0, 0, 255, //
                          0, -1, 0, 0, 255, //
                          0, 0, -1, 0, 255, //
                          0, 0, 0, 1, 0, //
                        ]),
                        child: titleImage,
                      );
                    },
                  ),
                ),
              ),
            ),
          ),

          // 4. Buttons Section: Centered on mobile, center-right on web
          SafeArea(
            child: Align(
              alignment: isMobile
                  ? const Alignment(0, 0.45)
                  : const Alignment(0.65, 0.15),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isMobile ? 500 : 500 * scale,
                  ),
                  child: _buildMenuButtons(
                    context,
                    ref,
                    l10n,
                    themeState.locale.languageCode,
                    soundEnabled,
                    soundNotifier,
                    emailProvider,
                    googleProvider,
                    scale,
                    isMobile,
                  ),
                ),
              ),
            ),
          ),

          // 5. Developer Names: Container completely removed for both mobile and web
          Positioned(
            bottom: isMobile ? 14 : 14 * scale,
            right: isMobile ? 0 : 18 * scale,
            left: isMobile ? 0 : null,
            child: SafeArea(
              top: false,
              left: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: isMobile
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.end,
                children: [
                  Text(
                    l10n.authors,
                    textAlign: isMobile ? TextAlign.center : TextAlign.right,
                    style: GoogleFonts.gaegu(
                      fontSize: isMobile ? 18 : 18 * scale,
                      fontWeight: FontWeight.w400,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(height: isMobile ? 2 : 2 * scale),
                  Text(
                    l10n.soundCredit,
                    textAlign: isMobile ? TextAlign.center : TextAlign.right,
                    style: GoogleFonts.gaegu(
                      fontSize: isMobile ? 15 : 15 * scale,
                      fontWeight: FontWeight.w400,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuButtons(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    String currentLangCode,
    bool soundEnabled,
    SoundController soundNotifier,
    fb_auth.EmailAuthProvider emailProvider,
    GoogleProvider googleProvider,
    double scale,
    bool isMobile,
  ) {
    final currentLang = _currentLanguageOption(currentLangCode);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CuteMenuButton(
          scale: scale,
          icon: Icons.play_arrow_rounded,
          title: l10n.play,
          backgroundColor: const Color.fromARGB(255, 255, 146, 209),
          foregroundColor: Colors.white,
          onPressed: () => _showLoginDialog(
            context,
            emailProvider,
            googleProvider,
            l10n,
          ),
        ),
        SizedBox(height: isMobile ? 12 : 20 * scale),
        _CuteMenuButton(
          scale: scale,
          icon: Icons.language_rounded,
          title: l10n.selectLanguage,
          backgroundColor: const Color.fromARGB(255, 255, 146, 209),
          foregroundColor: Colors.white,
          valueBadge: '${currentLang.flag} ${currentLang.name}',
          onPressed: () => _showLanguageDialog(
            context,
            ref,
            currentLangCode,
            l10n,
          ),
        ),
        SizedBox(height: isMobile ? 12 : 20 * scale),
        _CuteMenuButton(
          scale: scale,
          icon: soundEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
          title: l10n.sound,
          backgroundColor: const Color.fromARGB(255, 255, 146, 209),
          foregroundColor: Colors.white,
          valueBadge: soundEnabled ? l10n.soundOn : l10n.soundOff,
          onPressed: () => soundNotifier.toggle(),
        ),
        SizedBox(height: isMobile ? 12 : 20 * scale),
        _CuteMenuButton(
          scale: scale,
          icon: Icons.emoji_events_rounded,
          title: l10n.leaderboardTitle,
          backgroundColor: const Color.fromARGB(255, 255, 146, 209),
          foregroundColor: Colors.white,
          onPressed: () => _showLeaderboardDialog(context, l10n),
        ),
      ],
    );
  }

  // --- Dialogs ---

  void _showLeaderboardDialog(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final screenHeight = MediaQuery.sizeOf(context).height;

    showDialog(
      context: context,
      builder: (dialogCtx) => Dialog(
        backgroundColor: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.emoji_events_rounded,
                          color: Colors.amber,
                          size: 26,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          l10n.leaderboardTitle,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _PublicLeaderboardCard(
                  l10n: l10n,
                  scale: 1.0,
                  maxHeight: (screenHeight * 0.58).clamp(280.0, 460.0),
                  embeddedInDialog: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showLoginDialog(
    BuildContext context,
    fb_auth.EmailAuthProvider emailProvider,
    GoogleProvider googleProvider,
    AppLocalizations l10n,
  ) {
    final theme = Theme.of(context);

    showDialog(
      context: context,
      builder: (dialogCtx) => Dialog(
        backgroundColor: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Login',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(dialogCtx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  fb_auth.FirebaseUIActions(
                    actions: [
                      fb_auth.AuthStateChangeAction<fb_auth.SignedIn>((
                        ctx,
                        state,
                      ) {
                        Navigator.of(dialogCtx).pop();
                        context.go('/history');
                      }),
                      fb_auth.AuthStateChangeAction<fb_auth.UserCreated>((
                        ctx,
                        state,
                      ) {
                        Navigator.of(dialogCtx).pop();
                        context.go('/history');
                      }),
                    ],
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        fb_auth.LoginView(
                          action: fb_auth.AuthAction.signIn,
                          providers: [emailProvider],
                          showTitle: false,
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              l10n.semConta,
                              style: theme.textTheme.bodyMedium,
                            ),
                            InkWell(
                              onTap: () {
                                Navigator.of(dialogCtx).pop();
                                _showRegisterDialog(
                                  context,
                                  emailProvider,
                                  googleProvider,
                                  l10n,
                                );
                              },
                              child: Text(
                                l10n.criaConta,
                                style: TextStyle(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.bold,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Divider(
                                color: theme.colorScheme.outlineVariant
                                    .withValues(alpha: 0.5),
                              ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                l10n.or,
                                style: TextStyle(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Divider(
                                color: theme.colorScheme.outlineVariant
                                    .withValues(alpha: 0.5),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        fb_auth.OAuthProviderButton(
                          provider: googleProvider,
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          icon: const Icon(Icons.person_outline_rounded),
                          label: Text(l10n.playAsGuest),
                          onPressed: () {
                            Navigator.of(dialogCtx).pop();
                            context.go('/history');
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showRegisterDialog(
    BuildContext context,
    fb_auth.EmailAuthProvider emailProvider,
    GoogleProvider googleProvider,
    AppLocalizations l10n,
  ) {
    final theme = Theme.of(context);

    showDialog(
      context: context,
      builder: (dialogCtx) => Dialog(
        backgroundColor: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.criaConta,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(dialogCtx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  fb_auth.FirebaseUIActions(
                    actions: [
                      fb_auth.AuthStateChangeAction<fb_auth.SignedIn>((
                        ctx,
                        state,
                      ) {
                        Navigator.of(dialogCtx).pop();
                        context.go('/history');
                      }),
                      fb_auth.AuthStateChangeAction<fb_auth.UserCreated>((
                        ctx,
                        state,
                      ) {
                        Navigator.of(dialogCtx).pop();
                        context.go('/history');
                      }),
                    ],
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        fb_auth.LoginView(
                          action: fb_auth.AuthAction.signUp,
                          providers: [emailProvider],
                          showTitle: false,
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              l10n.jaTemConta,
                              style: theme.textTheme.bodyMedium,
                            ),
                            InkWell(
                              onTap: () {
                                Navigator.of(dialogCtx).pop();
                                _showLoginDialog(
                                  context,
                                  emailProvider,
                                  googleProvider,
                                  l10n,
                                );
                              },
                              child: Text(
                                l10n.login,
                                style: TextStyle(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.bold,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Divider(
                                color: theme.colorScheme.outlineVariant
                                    .withValues(alpha: 0.5),
                              ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                l10n.or,
                                style: TextStyle(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Divider(
                                color: theme.colorScheme.outlineVariant
                                    .withValues(alpha: 0.5),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        fb_auth.OAuthProviderButton(
                          provider: googleProvider,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showLanguageDialog(
    BuildContext context,
    WidgetRef ref,
    String currentLang,
    AppLocalizations l10n,
  ) {
    final theme = Theme.of(context);
    final themeNotifier = ref.read(themeProvider.notifier);

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Row(
          children: [
            Icon(Icons.language_rounded, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l10n.selectLanguage,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 360,
          height: 420,
          child: ListView.separated(
            itemCount: _supportedLanguages.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (ctx, index) {
              final lang = _supportedLanguages[index];
              return _CuteOptionTile(
                label: lang.name,
                emoji: lang.flag,
                isSelected: currentLang == lang.code,
                onTap: () {
                  themeNotifier.setLocale(Locale(lang.code));
                  Navigator.of(dialogCtx).pop();
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

// --- Cute Reusable UI Widgets ---

class _CuteMenuButton extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? valueBadge;
  final VoidCallback onPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double scale;

  const _CuteMenuButton({
    this.scale = 1.0,
    required this.icon,
    required this.title,
    this.valueBadge,
    required this.onPressed,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMobile = MediaQuery.sizeOf(context).width < 900 ||
        MediaQuery.sizeOf(context).width < MediaQuery.sizeOf(context).height;
    final borderRadius = BorderRadius.circular(45);

    final bgColor = backgroundColor ??
        theme.colorScheme.surface.withValues(alpha: 0.94);

    final fgColor = foregroundColor ?? theme.colorScheme.onSurface;

    return Container(
      height: isMobile ? 68 : 100 * scale,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: borderRadius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Icon(icon, color: fgColor, size: isMobile ? 24 : 28 * scale),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.gaegu(
                      color: fgColor,
                      fontSize: isMobile ? 26 : 35 * scale,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (valueBadge != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      valueBadge!,
                      style: TextStyle(
                        color: theme.colorScheme.onPrimaryContainer,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: fgColor.withValues(alpha: 0.6),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CuteOptionTile extends StatelessWidget {
  final String label;
  final String? emoji;
  final bool isSelected;
  final VoidCallback onTap;

  const _CuteOptionTile({
    required this.label,
    this.emoji,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: isSelected
          ? theme.colorScheme.primaryContainer
          : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              if (emoji != null) ...[
                Text(emoji!, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected
                        ? theme.colorScheme.onPrimaryContainer
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ),
              if (isSelected)
                Icon(
                  Icons.check_circle_rounded,
                  color: theme.colorScheme.primary,
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PublicLeaderboardCard extends ConsumerWidget {
  final AppLocalizations l10n;
  final double scale;
  final double maxHeight;
  final bool embeddedInDialog;

  const _PublicLeaderboardCard({
    required this.l10n,
    required this.scale,
    required this.maxHeight,
    this.embeddedInDialog = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final firestoreService = ref.watch(firestoreServiceProvider);

    return DefaultTabController(
      length: DifficultyLevel.values.length,
      child: Container(
        height: maxHeight,
        decoration: embeddedInDialog
            ? null
            : BoxDecoration(
                color: theme.colorScheme.surface.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
        child: Column(
          children: [
            if (!embeddedInDialog)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
                child: Row(
                  children: [
                    const Icon(
                      Icons.emoji_events_rounded,
                      color: Colors.amber,
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.leaderboardTitle,
                        style: GoogleFonts.gaegu(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.center,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
              tabs: [
                Tab(text: l10n.easy),
                Tab(text: l10n.intermediate),
                Tab(text: l10n.advanced),
                Tab(text: l10n.hard),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: DifficultyLevel.values.map((diff) {
                  return FutureBuilder<List<LeaderboardEntry>>(
                    future: firestoreService.getLeaderboard(diff, limit: 10),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return Center(
                          child: LoadingAnimationWidget.staggeredDotsWave(
                            color: theme.colorScheme.primary,
                            size: 36,
                          ),
                        );
                      }

                      final entries = snapshot.data ?? [];
                      if (entries.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Text(
                              l10n.leaderboardEmpty,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        );
                      }

                      return ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        itemCount: entries.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          final rank = index + 1;
                          final medal = switch (rank) {
                            1 => '🥇',
                            2 => '🥈',
                            3 => '🥉',
                            _ => '#$rank',
                          };
                          final highlightColor = switch (rank) {
                            1 => Colors.amber.withValues(alpha: 0.18),
                            2 => Colors.blueGrey.withValues(alpha: 0.14),
                            3 => Colors.deepOrange.withValues(alpha: 0.14),
                            _ => theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.35),
                          };

                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: highlightColor,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 34,
                                  child: Text(
                                    medal,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: rank <= 3 ? 20 : 14,
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    entry.displayName,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: rank <= 3
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  l10n.leaderboardPoints(entry.score),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}