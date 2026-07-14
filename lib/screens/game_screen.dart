import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_assets.dart';

/// What is hidden behind a hay bale.
enum BaleContent { egg, crow, empty }

/// Flow of a single level.
enum GamePhase { peek, play, levelClear, won, lost }

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  static const int maxLevels = 40;
  static const String _bestKey = 'straw_run_best_level';
  static const String _eggsKey = 'straw_run_total_eggs';

  final math.Random _rng = math.Random();
  late final AnimationController _idle;

  int _level = 1;
  int _score = 0; // eggs found in this run
  int _bestLevel = 0; // best level reached ever (persisted)
  int _totalEggs = 0; // all-time collected eggs (persisted)

  int _columns = 3;
  List<BaleContent> _contents = <BaleContent>[];
  List<bool> _open = <bool>[]; // whether the content is currently visible
  bool _locked = false;
  GamePhase _phase = GamePhase.peek;
  String _hint = '';

  Timer? _peekTimer;
  SharedPreferences? _prefs;

  @override
  void initState() {
    super.initState();
    _idle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
    _loadPrefs();
    _startLevel(_level);
  }

  Future<void> _loadPrefs() async {
    _prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _bestLevel = _prefs?.getInt(_bestKey) ?? 0;
      _totalEggs = _prefs?.getInt(_eggsKey) ?? 0;
    });
  }

  /// Number of bales and crows for a given level.
  ({int bales, int crows}) _levelConfig(int level) {
    int bales;
    if (level <= 4) {
      bales = 3;
    } else if (level <= 10) {
      bales = 4;
    } else if (level <= 18) {
      bales = 6;
    } else if (level <= 28) {
      bales = 8;
    } else {
      bales = 9;
    }
    int crows = 1 + (level ~/ 6);
    final int maxCrows = math.max(1, bales - 2);
    crows = crows.clamp(1, maxCrows);
    return (bales: bales, crows: crows);
  }

  int _columnsFor(int count) {
    switch (count) {
      case 3:
        return 3;
      case 4:
        return 2;
      case 6:
        return 3;
      case 8:
        return 4;
      case 9:
        return 3;
      default:
        return 3;
    }
  }

  void _startLevel(int level) {
    _peekTimer?.cancel();
    final config = _levelConfig(level);
    final int empties = config.bales - config.crows - 1;

    final List<BaleContent> layout = <BaleContent>[
      BaleContent.egg,
      ...List<BaleContent>.filled(config.crows, BaleContent.crow),
      ...List<BaleContent>.filled(empties < 0 ? 0 : empties, BaleContent.empty),
    ];
    layout.shuffle(_rng);

    setState(() {
      _level = level;
      _contents = layout;
      _columns = _columnsFor(layout.length);
      _open = List<bool>.filled(layout.length, true); // peek: reveal everything
      _phase = GamePhase.peek;
      _locked = false;
      _hint = 'Watch closely — remember the golden egg!';
    });

    // Peek time grows a little with the number of bales, but stays short.
    final int peekMs = (1100 + layout.length * 130).clamp(1100, 2400);
    _peekTimer = Timer(Duration(milliseconds: peekMs), () {
      if (!mounted) return;
      setState(() {
        _open = List<bool>.filled(_contents.length, false); // cover them up
        _phase = GamePhase.play;
        _hint = 'Where is the golden egg? Tap a hay bale!';
      });
    });
  }

  Future<void> _persistProgress(int clearedLevel) async {
    if (clearedLevel > _bestLevel) {
      _bestLevel = clearedLevel;
      await _prefs?.setInt(_bestKey, _bestLevel);
    }
    await _prefs?.setInt(_eggsKey, _totalEggs);
  }

  void _onTapBale(int index) {
    if (_phase != GamePhase.play || _locked || _open[index]) return;
    HapticFeedback.lightImpact();
    setState(() => _open[index] = true);

    switch (_contents[index]) {
      case BaleContent.egg:
        _locked = true;
        _score++;
        _totalEggs++;
        _persistProgress(_level);
        setState(() {
          _phase = GamePhase.levelClear;
          _hint = 'Golden egg found!';
        });
        Future<void>.delayed(const Duration(milliseconds: 950), () {
          if (!mounted) return;
          if (_level >= maxLevels) {
            setState(() => _phase = GamePhase.won);
          } else {
            _startLevel(_level + 1);
          }
        });
        break;
      case BaleContent.empty:
        HapticFeedback.selectionClick();
        setState(() => _hint = 'Only a feather… keep looking!');
        break;
      case BaleContent.crow:
        HapticFeedback.heavyImpact();
        _locked = true;
        _persistProgress(_level - 1);
        setState(() {
          _phase = GamePhase.lost;
          _hint = 'The crow got you!';
        });
        break;
    }
  }

  void _retryLevel() => _startLevel(_level);

  void _restartRun() {
    _score = 0;
    _startLevel(1);
  }

  @override
  void dispose() {
    _peekTimer?.cancel();
    _idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(AppAssets.backgroundFarm, fit: BoxFit.cover),
          Container(color: Colors.black.withValues(alpha: 0.04)),
          SafeArea(
            child: Column(
              children: <Widget>[
                _buildTopUi(),
                _buildHintBanner(),
                Expanded(child: _buildField()),
              ],
            ),
          ),
          if (_phase == GamePhase.lost) _buildLoseScreen(),
          if (_phase == GamePhase.won) _buildWinScreen(),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TOP UI / STATS
  // ---------------------------------------------------------------------------

  Widget _buildTopUi() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              _circleButton(
                icon: Icons.home_rounded,
                onTap: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 10),
              Expanded(child: _levelProgress()),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: <Widget>[
              _statPill(icon: Icons.emoji_events_rounded, label: 'BEST', value: 'Lv $_bestLevel'),
              _statPill(icon: Icons.star_rounded, label: 'SCORE', value: '$_score'),
              _statPill(imageAsset: AppAssets.goldenEgg, label: 'EGGS', value: '$_totalEggs'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _levelProgress() {
    final double value = (_level / maxLevels).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(20),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'LEVEL $_level / $maxLevels',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w900,
              color: Color(0xFF6B4A17),
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 8,
              color: const Color(0xFFE7D6B0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: value,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: <Color>[Color(0xFFFFD34E), Color(0xFFF6870F)],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _circleButton({required IconData icon, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.9),
          shape: BoxShape.circle,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Icon(icon, color: const Color(0xFF6B4A17)),
      ),
    );
  }

  Widget _statPill({
    IconData? icon,
    String? imageAsset,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(18),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (imageAsset != null)
            Image.asset(imageAsset, width: 20, height: 20)
          else if (icon != null)
            Icon(icon, size: 18, color: const Color(0xFFF6870F)),
          const SizedBox(width: 6),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF9A7B3F),
                  letterSpacing: 0.8,
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF6B4A17),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHintBanner() {
    final bool celebrate = _phase == GamePhase.levelClear;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
        decoration: BoxDecoration(
          color: celebrate
              ? const Color(0xFF2E9E4F).withValues(alpha: 0.9)
              : Colors.black.withValues(alpha: 0.38),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          _hint,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // PLAY FIELD (hay in the centre, chicken at the bottom)
  // ---------------------------------------------------------------------------

  Widget _buildField() {
    return Column(
      children: <Widget>[
        Expanded(
          child: Center(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return _buildGrid(constraints);
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Image.asset(
            AppAssets.chicken,
            width: MediaQuery.of(context).size.width * 0.42,
          ),
        ),
      ],
    );
  }

  Widget _buildGrid(BoxConstraints constraints) {
    const double spacing = 12;
    final int cols = _columns;
    double size = (constraints.maxWidth - spacing * (cols + 1)) / cols;
    size = size.clamp(64.0, 128.0);

    final int rowCount = (_contents.length / cols).ceil();
    final List<Widget> rows = <Widget>[];
    for (int r = 0; r < rowCount; r++) {
      final List<Widget> children = <Widget>[];
      for (int c = 0; c < cols; c++) {
        final int idx = r * cols + c;
        if (idx >= _contents.length) break;
        children.add(
          Padding(
            padding: const EdgeInsets.all(spacing / 2),
            child: _Bale(
              idle: _idle,
              index: idx,
              open: _open[idx],
              content: _contents[idx],
              size: size,
              onTap: () => _onTapBale(idx),
            ),
          ),
        );
      }
      rows.add(
        Row(mainAxisAlignment: MainAxisAlignment.center, children: children),
      );
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: rows,
    );
  }

  // ---------------------------------------------------------------------------
  // WIN / LOSE SCREENS
  // ---------------------------------------------------------------------------

  Widget _buildLoseScreen() {
    return _OverlayPanel(
      accent: const Color(0xFFD64545),
      image: AppAssets.crow,
      title: 'Game Over',
      subtitle: 'A sneaky crow was hiding there!',
      stats: <({String label, String value})>[
        (label: 'Reached', value: 'Lv $_level'),
        (label: 'Eggs', value: '$_score'),
        (label: 'Best', value: 'Lv $_bestLevel'),
      ],
      primaryLabel: 'TRY AGAIN',
      onPrimary: _retryLevel,
      onHome: () => Navigator.of(context).pop(),
    );
  }

  Widget _buildWinScreen() {
    return _OverlayPanel(
      accent: const Color(0xFF2E9E4F),
      image: AppAssets.goldenEgg,
      title: 'You Win!',
      subtitle: 'All $maxLevels levels complete. Amazing!',
      stats: <({String label, String value})>[
        (label: 'Levels', value: '$maxLevels'),
        (label: 'Eggs', value: '$_score'),
        (label: 'Total', value: '$_totalEggs'),
      ],
      primaryLabel: 'PLAY AGAIN',
      onPrimary: _restartRun,
      onHome: () => Navigator.of(context).pop(),
    );
  }
}

// -----------------------------------------------------------------------------
// A single animated hay bale.
// -----------------------------------------------------------------------------

class _Bale extends StatelessWidget {
  const _Bale({
    required this.idle,
    required this.index,
    required this.open,
    required this.content,
    required this.size,
    required this.onTap,
  });

  final Animation<double> idle;
  final int index;
  final bool open;
  final BaleContent content;
  final double size;
  final VoidCallback onTap;

  String get _hiddenAsset {
    switch (content) {
      case BaleContent.egg:
        return AppAssets.goldenEgg;
      case BaleContent.crow:
        return AppAssets.crow;
      case BaleContent.empty:
        return AppAssets.feather;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: size,
        height: size * 1.08,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            // Soft shadow on the ground.
            Positioned(
              bottom: 0,
              child: Container(
                width: size * 0.7,
                height: size * 0.14,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(size),
                ),
              ),
            ),
            // Hidden object underneath the bale.
            AnimatedScale(
              scale: open ? 1.0 : 0.35,
              duration: const Duration(milliseconds: 450),
              curve: Curves.elasticOut,
              child: AnimatedOpacity(
                opacity: open ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 260),
                child: Padding(
                  padding: EdgeInsets.all(size * 0.1),
                  child: Image.asset(_hiddenAsset, fit: BoxFit.contain),
                ),
              ),
            ),
            // The hay bale that covers the object, with a gentle idle wobble.
            AnimatedBuilder(
              animation: idle,
              builder: (BuildContext context, Widget? child) {
                final double t =
                    math.sin(idle.value * 2 * math.pi + index * 0.8);
                final double dy = open ? 0.0 : t * size * 0.03;
                final double rot = open ? 0.0 : t * 0.045;
                return Transform.translate(
                  offset: Offset(0, dy),
                  child: Transform.rotate(angle: rot, child: child),
                );
              },
              child: AnimatedScale(
                scale: open ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeInBack,
                child: AnimatedOpacity(
                  opacity: open ? 0.0 : 1.0,
                  duration: const Duration(milliseconds: 240),
                  child: Image.asset(AppAssets.hayBale, fit: BoxFit.contain),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Reusable win/lose overlay panel.
// -----------------------------------------------------------------------------

class _OverlayPanel extends StatelessWidget {
  const _OverlayPanel({
    required this.accent,
    required this.image,
    required this.title,
    required this.subtitle,
    required this.stats,
    required this.primaryLabel,
    required this.onPrimary,
    required this.onHome,
  });

  final Color accent;
  final String image;
  final String title;
  final String subtitle;
  final List<({String label, String value})> stats;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.62),
      alignment: Alignment.center,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.8, end: 1.0),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutBack,
        builder: (BuildContext context, double scale, Widget? child) {
          return Transform.scale(scale: scale, child: child);
        },
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 34),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 26),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: accent, width: 4),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Image.asset(image, height: 96),
              const SizedBox(height: 10),
              Text(
                title,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: accent,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF6B4A17),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: stats
                    .map((s) => _stat(s.label, s.value))
                    .toList(growable: false),
              ),
              const SizedBox(height: 22),
              _button(primaryLabel, onPrimary, filled: true),
              const SizedBox(height: 10),
              _button('HOME', onHome, filled: false),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Column(
      children: <Widget>[
        Text(
          value,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w900,
            color: Color(0xFFF6870F),
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF9A7B3F),
          ),
        ),
      ],
    );
  }

  Widget _button(String label, VoidCallback onTap, {required bool filled}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: filled
              ? const LinearGradient(
                  colors: <Color>[Color(0xFFFFC93C), Color(0xFFF6870F)],
                )
              : null,
          color: filled ? null : Colors.white,
          border: Border.all(color: const Color(0xFFF6A821), width: 3),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
            color: filled ? Colors.white : const Color(0xFFF6870F),
          ),
        ),
      ),
    );
  }
}
