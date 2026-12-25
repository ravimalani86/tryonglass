import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Google's public test IDs. Replace IDs here AND the manifest app ID when
/// your own AdMob app is ready. Never click production ads during testing.
class AdConfig {
  static const enabled = true;
  static const banner = 'ca-app-pub-3940256099942544/6300978111';
  static const native = 'ca-app-pub-3940256099942544/2247696110';
  static const interstitial = 'ca-app-pub-3940256099942544/1033173712';
  static const appOpen = 'ca-app-pub-3940256099942544/9257395921';
  // Use either banner or native on Home, not both at once.
  static const useNativeOnHome = false;
  static const sessionsBetweenInterstitials = 3;
  static const minInterstitialGap = Duration(minutes: 3);
}

class Ads extends ChangeNotifier {
  Ads._();
  static final instance = Ads._();
  bool ready = false;
  bool privacyRequired = false;
  bool _initialized = false;
  bool _loading = false;
  bool _showing = false;
  InterstitialAd? _interstitial;
  int _sessions = 0;
  DateTime? _lastFullScreen;

  Future<void> initialize({bool Function()? canPresentConsent}) async {
    if (!AdConfig.enabled || _initialized) return;
    _initialized = true;
    try {
      final done = Completer<void>();
      void finish() { if (!done.isCompleted) done.complete(); }
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        () {
          if (canPresentConsent?.call() ?? true) {
            ConsentForm.loadAndShowConsentFormIfRequired((_) => finish());
          } else {
            finish();
          }
        },
        (_) => finish(),
      );
      // Do not start ad requests until consent allows them.
      await done.future;
      await _updateConsent();
    } catch (e) {
      debugPrint('Ads initialization: $e');
    }
  }

  Future<void> _updateConsent() async {
    final status = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
    privacyRequired = status == PrivacyOptionsRequirementStatus.required;
    final canRequest = await ConsentInformation.instance.canRequestAds();
    if (canRequest && !ready) {
      await MobileAds.instance.initialize();
    } else if (!canRequest) {
      _interstitial?.dispose();
      _interstitial = null;
    }
    ready = canRequest;
    notifyListeners();
    if (ready) _loadInterstitial();
  }

  Future<void> privacyOptions() async {
    final done = Completer<void>();
    await ConsentForm.showPrivacyOptionsForm((_) {
      if (!done.isCompleted) done.complete();
    });
    await done.future;
    await _updateConsent();
  }

  void _loadInterstitial() {
    if (!ready || _loading || _interstitial != null) return;
    _loading = true;
    InterstitialAd.load(
      adUnitId: AdConfig.interstitial,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _loading = false;
          if (!ready) { ad.dispose(); return; }
          _interstitial = ad;
        },
        onAdFailedToLoad: (_) => _loading = false,
      ),
    );
  }

  /// Called only at the natural return to Home after a completed preview.
  Future<void> completedSession() async {
    if (!ready) return;
    _sessions++;
    final ad = _interstitial;
    if (_sessions < AdConfig.sessionsBetweenInterstitials || ad == null || _showing ||
        (_lastFullScreen != null && DateTime.now().difference(_lastFullScreen!) < AdConfig.minInterstitialGap)) {
      _loadInterstitial();
      return;
    }
    _interstitial = null;
    _showing = true;
    _sessions = 0;
    _lastFullScreen = DateTime.now();
    final done = Completer<void>();
    void finish(InterstitialAd ad) {
      ad.dispose();
      _showing = false;
      _loadInterstitial();
      if (!done.isCompleted) done.complete();
    }
    ad.fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdDismissedFullScreenContent: finish,
      onAdFailedToShowFullScreenContent: (ad, _) => finish(ad),
    );
    try {
      await ad.show();
      await done.future;
    } catch (_) { finish(ad); }
  }

  /// Load only during cold-start Splash; if it isn't ready quickly, skip it
  /// rather than surprising the user on Home or Camera.
  Future<void> coldStart({required bool Function() stillOnSplash}) async {
    if (!ready || _showing || !stillOnSplash()) return;
    final loaded = Completer<AppOpenAd?>();
    try {
      await AppOpenAd.load(
        adUnitId: AdConfig.appOpen,
        request: const AdRequest(),
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (ad) {
            if (loaded.isCompleted) { ad.dispose(); return; }
            loaded.complete(ad);
          },
          onAdFailedToLoad: (_) {
            if (!loaded.isCompleted) loaded.complete(null);
          },
        ),
      );
      final ad = await loaded.future.timeout(const Duration(seconds: 2), onTimeout: () {
        if (!loaded.isCompleted) loaded.complete(null);
        return null;
      });
      if (ad == null) return;
      if (!stillOnSplash() || !ready) { ad.dispose(); return; }
      _showing = true;
      _lastFullScreen = DateTime.now();
      final displayed = Completer<void>();
      void finish(AppOpenAd ad) {
        ad.dispose();
        _showing = false;
        if (!displayed.isCompleted) displayed.complete();
      }
      ad.fullScreenContentCallback = FullScreenContentCallback<AppOpenAd>(
        onAdDismissedFullScreenContent: finish,
        onAdFailedToShowFullScreenContent: (ad, _) => finish(ad),
      );
      try { await ad.show(); await displayed.future; } catch (_) { finish(ad); }
    } catch (e) { debugPrint('App open skipped: $e'); }
  }
}

class HomeAd extends StatefulWidget {
  const HomeAd({super.key});
  @override
  State<HomeAd> createState() => _HomeAdState();
}

class _HomeAdState extends State<HomeAd> {
  BannerAd? _banner;
  NativeAd? _native;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    Ads.instance.addListener(_onConsent);
    _onConsent();
  }

  void _onConsent() {
    if (!mounted) return;
    if (!Ads.instance.ready) {
      _banner?.dispose();
      _native?.dispose();
      _banner = null;
      _native = null;
      setState(() => _loaded = false);
      return;
    }
    if (_banner != null || _native != null) return;
    if (AdConfig.useNativeOnHome) {
      _native = NativeAd(
        adUnitId: AdConfig.native,
        request: const AdRequest(),
        nativeTemplateStyle: NativeTemplateStyle(templateType: TemplateType.small),
        listener: NativeAdListener(
          onAdLoaded: (ad) { if (mounted && identical(ad, _native)) setState(() => _loaded = true); },
          onAdFailedToLoad: (ad, _) {
            ad.dispose();
            if (identical(ad, _native)) _native = null;
          },
        ),
      )..load();
    } else {
      _banner = BannerAd(
        size: AdSize.banner,
        adUnitId: AdConfig.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (ad) { if (mounted && identical(ad, _banner)) setState(() => _loaded = true); },
          onAdFailedToLoad: (ad, _) {
            ad.dispose();
            if (identical(ad, _banner)) _banner = null;
          },
        ),
      )..load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ad = _native ?? _banner;
    if (!_loaded || ad == null || !Ads.instance.ready) return const SizedBox.shrink();
    if (_native != null) return SizedBox(height: 110, child: AdWidget(ad: _native!));
    return SizedBox(
      height: 58,
      child: Center(
        child: SizedBox(width: 320, height: 50, child: AdWidget(ad: _banner!)),
      ),
    );
  }

  @override
  void dispose() {
    Ads.instance.removeListener(_onConsent);
    _banner?.dispose();
    _native?.dispose();
    super.dispose();
  }
}
