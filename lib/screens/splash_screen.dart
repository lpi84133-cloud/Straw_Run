import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_assets.dart';
import '../main.dart';
import 'home_screen.dart';

/// Loading screen shown on cold start.
///
/// Behaviour (per product requirements):
///  * Works both in portrait and landscape (uses the matching artwork).
///  * A horizontal progress bar fills left -> right.
///  * The bar starts empty and grows in stages together with a percentage
///    counter, both perfectly in sync.
///  * The bar only fills completely (100%) right before the game launches.
///  * "Loading" (with animated dots) sits above the bar, the percentage below.
///  * The whole process always completes and never gets stuck (<= 10 seconds).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const Duration _tick = Duration(milliseconds: 60);

  double _progress = 0.0;
  int _dotCount = 0;
  bool _assetsReady = false;
  bool _navigated = false;
  bool _precacheStarted = false;

  Timer? _progressTimer;
  Timer? _dotsTimer;
  Timer? _safetyTimer;
  final math.Random _rng = math.Random();

  @override
  void initState() {
    super.initState();
    allowAllOrientations();

    _progressTimer = Timer.periodic(_tick, _onTick);
    _dotsTimer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (!mounted) return;
      setState(() => _dotCount = (_dotCount + 1) % 4);
    });

    // Hard safety net: even if pre-caching stalls, never block longer than
    // this so the app always launches quickly for reviewers / offline users.
    _safetyTimer = Timer(const Duration(seconds: 6), () {
      _assetsReady = true;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precacheStarted) return;
    _precacheStarted = true;
    _warmUpAssets();
  }

  Future<void> _warmUpAssets() async {
    try {
      await Future.wait(
        AppAssets.preloadAll.map(
          (String path) => precacheImage(AssetImage(path), context),
        ),
      );
    } catch (_) {
      // Ignore: assets are bundled, but we never want a failure to block start.
    } finally {
      _assetsReady = true;
    }
  }

  void _onTick(Timer timer) {
    if (!mounted) return;
    setState(() {
      // Staged growth: quick early on, gently slowing down as it approaches
      // the end so the counter visibly "steps" up.
      final double remaining = 1.0 - _progress;
      final double step = 0.010 + _rng.nextDouble() * 0.028 * remaining + 0.006;

      // Hold just below the finish line until everything is actually ready,
      // then let it complete to 100% right before launching.
      if (!_assetsReady) {
        _progress = math.min(_progress + step, 0.95);
      } else {
        _progress = math.min(_progress + step, 1.0);
      }
    });

    if (_progress >= 1.0 && _assetsReady) {
      timer.cancel();
      _finish();
    }
  }

  Future<void> _finish() async {
    if (_navigated) return;
    _navigated = true;
    // Let the user perceive the full bar for a brief moment.
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;
    await lockPortrait();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, Animation<double> a, Animation<double> b) =>
            const HomeScreen(),
        transitionsBuilder:
            (_, Animation<double> anim, Animation<double> sec, Widget child) {
          return FadeTransition(opacity: anim, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    _dotsTimer?.cancel();
    _safetyTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: OrientationBuilder(
        builder: (BuildContext context, Orientation orientation) {
          final bool isLandscape = orientation == Orientation.landscape;
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(
                isLandscape
                    ? AppAssets.horizontalLoading
                    : AppAssets.verticalLoading,
                fit: BoxFit.cover,
              ),
              isLandscape ? _buildLandscape() : _buildPortrait(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPortrait() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 0, 28, 46),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            _loadingText(fontSize: 24),
            const SizedBox(height: 16),
            _progressBar(height: 26),
            const SizedBox(height: 14),
            _percentText(fontSize: 22),
          ],
        ),
      ),
    );
  }

  Widget _buildLandscape() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            _loadingText(fontSize: 20),
            const SizedBox(height: 10),
            FractionallySizedBox(
              widthFactor: 0.42,
              child: _progressBar(height: 16),
            ),
            const SizedBox(height: 8),
            _percentText(fontSize: 18),
          ],
        ),
      ),
    );
  }

  Widget _loadingText({required double fontSize}) {
    final String dots = '.' * _dotCount;
    return Text(
      'Loading$dots',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        color: Colors.white,
        letterSpacing: 1.2,
        shadows: const <Shadow>[
          Shadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
    );
  }

  Widget _percentText({required double fontSize}) {
    final int percent = (_progress * 100).clamp(0, 100).round();
    return Text(
      '$percent%',
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w800,
        color: Colors.white,
        shadows: const <Shadow>[
          Shadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
    );
  }

  Widget _progressBar({required double height}) {
    final double value = _progress.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(height),
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              return AnimatedContainer(
                duration: _tick,
                width: constraints.maxWidth * value,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(height),
                  gradient: const LinearGradient(
                    colors: <Color>[Color(0xFFFFD34E), Color(0xFFF6870F)],
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: const Color(0xFFF6A821).withValues(alpha: 0.6),
                      blurRadius: 8,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
