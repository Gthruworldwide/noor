/// عناصر التصميم المشتركة لقسم «الفلك وأسرار السماء».
/// الرسم كله بـ CustomPainter، والحركة تتوقف مع «تقليل الحركة» في النظام.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/noor_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../l10n/app_localizations_ar.dart';
import '../../models/education_models.dart';
import 'sky_palette.dart';

const double skyRadius = 20;
const double skyGap = 8;
const double skyTouchTarget = 48;

/// خلفية ليلية متدرجة بنجوم ثابتة generate من بذرة، وتلألؤ بطيء اختياري.
class SkyBackground extends StatefulWidget {
  const SkyBackground({
    super.key,
    required this.child,
    this.seed = 1407,
    this.animate = true,
  });

  final Widget child;
  final int seed;
  final bool animate;

  @override
  State<SkyBackground> createState() => _SkyBackgroundState();
}

class _SkyBackgroundState extends State<SkyBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 11),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce == _reduceMotion) return;
    setState(() => _reduceMotion = reduce);
    if (reduce || !widget.animate) {
      _controller.stop();
    } else {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stars = !widget.animate || _reduceMotion
        ? SkyStars(seed: widget.seed, phase: 0.45)
        : AnimatedBuilder(
            animation: _controller,
            builder: (context, _) =>
                SkyStars(seed: widget.seed, phase: _controller.value),
          );
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [SkyPalette.nightStart, SkyPalette.nightEnd],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(child: stars),
          Positioned.fill(child: widget.child),
        ],
      ),
    );
  }
}

/// لوحة رسم النجوم؛ القائمة تُبنى مرة واحدة في المنشئ ولا تُعاد في كل إطار.
class SkyStars extends LeafRenderObjectWidget {
  const SkyStars({super.key, required this.seed, required this.phase});

  final int seed;
  final double phase;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      SkyStarsRenderObject(seed: seed, phase: phase);

  @override
  void updateRenderObject(
    BuildContext context,
    SkyStarsRenderObject renderObject,
  ) {
    renderObject
      ..seed = seed
      ..phase = phase;
  }
}

class SkyStarsRenderObject extends RenderBox {
  SkyStarsRenderObject({required int seed, required this._phase})
    : _seed = seed,
      _stars = _buildStars(seed);

  int _seed;
  double _phase;
  final List<_Star> _stars;

  static List<_Star> _buildStars(int seed) {
    final random = math.Random(seed);
    return List<_Star>.generate(82, (_) {
      return _Star(
        dx: random.nextDouble(),
        dy: random.nextDouble() * 0.86,
        radius: 0.6 + random.nextDouble() * 1.35,
        phase: random.nextDouble() * math.pi * 2,
        bright: random.nextDouble() > 0.72,
      );
    }, growable: false);
  }

  set seed(int value) {
    if (value == _seed) return;
    _seed = value;
    _stars
      ..clear()
      ..addAll(_buildStars(value));
    markNeedsPaint();
  }

  set phase(double value) {
    if (value == _phase) return;
    _phase = value;
    markNeedsPaint();
  }

  @override
  bool get sizedByParent => true;

  @override
  void performResize() {
    size = constraints.biggest;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    for (final star in _stars) {
      final wave = (math.sin(_phase * math.pi * 2 + star.phase) + 1) / 2;
      final alpha = star.bright ? 0.42 + wave * 0.42 : 0.20 + wave * 0.20;
      canvas.drawCircle(
        offset + Offset(star.dx * size.width, star.dy * size.height),
        star.radius,
        Paint()..color = SkyPalette.starDust.withValues(alpha: alpha),
      );
    }
  }
}

class _Star {
  const _Star({
    required this.dx,
    required this.dy,
    required this.radius,
    required this.phase,
    required this.bright,
  });

  final double dx;
  final double dy;
  final double radius;
  final double phase;
  final bool bright;
}

/// لوحة شفافة بلا كروت رمادية؛ الحدود لمسة ذهبية خفيفة.
class SkyPanel extends StatelessWidget {
  const SkyPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = const EdgeInsets.only(bottom: skyGap * 2),
    this.onTap,
    this.semanticsLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final panel = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: SkyPalette.panelGlow,
        borderRadius: BorderRadius.circular(skyRadius),
        border: Border.all(color: SkyPalette.goldGlow),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33405A87),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
    if (semanticsLabel == null && onTap == null) return panel;
    return Semantics(
      label: semanticsLabel,
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(skyRadius),
        child: panel,
      ),
    );
  }
}

/// دخول قصير وهادئ للعناصر؛ مدته ٢٦٠–٣٢٠ مللي ثانية ويتجمد مع تقليل الحركة.
class SkyEntrance extends StatelessWidget {
  const SkyEntrance({super.key, required this.child, this.order = 0});

  final Widget child;
  final int order;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 240 + (order.clamp(0, 4)) * 20),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 14),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.eyebrow,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: skyGap),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      eyebrow!,
                      style: text.bodySmall?.copyWith(
                        color: SkyPalette.starDust,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                Text(
                  title,
                  style: text.titleLarge?.copyWith(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: NoorColors.sand,
                  ),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      subtitle!,
                      style: text.bodyMedium?.copyWith(
                        color: SkyPalette.starDust,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          trailing ?? const SizedBox.shrink(),
        ],
      ),
    );
  }
}

class StatChip extends StatelessWidget {
  const StatChip({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.valueColor,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: '$label: $value',
      child: Container(
        constraints: const BoxConstraints(minHeight: skyTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: SkyPalette.tealGlow,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: NoorColors.tealLight),
              const SizedBox(width: 6),
            ],
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: text.bodySmall?.copyWith(
                    color: SkyPalette.starDust,
                    fontSize: 12,
                  ),
                ),
                Text(
                  value,
                  style: text.titleMedium?.copyWith(
                    color: valueColor ?? NoorColors.sand,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SourceBadge extends StatelessWidget {
  const SourceBadge({super.key, required this.source, this.fetchedAt});

  final String source;
  final DateTime? fetchedAt;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    final label = fetchedAt == null
        ? l10n.source(source)
        : l10n.sourceFetchedAt(source, fetchedAt!.toLocal().toString());
    return Semantics(
      label: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            const Icon(
              Icons.account_tree_outlined,
              size: 16,
              color: SkyPalette.starDust,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: SkyPalette.starDust, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EvidenceTag extends StatelessWidget {
  const EvidenceTag({super.key, required this.kind});

  final EducationClaimKind kind;

  @override
  Widget build(BuildContext context) {
    final label = educationKindAr(kind);
    final color = switch (kind) {
      EducationClaimKind.verifiedScience => SkyPalette.evidenceScience,
      EducationClaimKind.historicalInterpretation => SkyPalette.evidenceHistory,
      EducationClaimKind.unverifiedClaim => SkyPalette.evidenceUnverified,
    };
    final icon = switch (kind) {
      EducationClaimKind.verifiedScience => Icons.verified_outlined,
      EducationClaimKind.historicalInterpretation => Icons.history_edu_outlined,
      EducationClaimKind.unverifiedClaim => Icons.report_problem_outlined,
    };
    return Semantics(
      label: 'وسم الدليل: $label',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.55)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// هيكل متحرك بسيط للحمل؛ يتجمد عند تفعيل تقليل الحركة.
class SkyLoadingView extends StatefulWidget {
  const SkyLoadingView(this.message, {super.key});

  final String message;

  @override
  State<SkyLoadingView> createState() => _SkyLoadingViewState();
}

class _SkyLoadingViewState extends State<SkyLoadingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final progress = reduce ? 0.5 : _controller.value;
    return SkyBackground(
      animate: false,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              child: SizedBox(
                width: 240,
                height: 132,
                child: CustomPaint(painter: SkyShimmerPainter(progress)),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              widget.message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: NoorColors.sand, fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }
}

class SkyShimmerPainter extends CustomPainter {
  const SkyShimmerPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rects = <Rect>[
      Rect.fromLTWH(0, 0, size.width * 0.62, 16),
      Rect.fromLTWH(size.width * 0.18, 28, size.width * 0.82, 10),
      Rect.fromLTWH(size.width * 0.34, 50, size.width * 0.66, 10),
      Rect.fromLTWH(0, 78, size.width, 54),
    ];
    for (var i = 0; i < rects.length; i++) {
      final rect = rects[i];
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(10));
      canvas.drawRRect(
        rrect,
        Paint()..color = SkyPalette.panelGlow.withValues(alpha: 0.9),
      );
      final shift = (progress + i * 0.18) % 1;
      final gradient = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          SkyPalette.panelGlow,
          SkyPalette.starDust.withValues(alpha: 0.28),
          SkyPalette.panelGlow,
        ],
        stops: [math.max(0.0, shift - 0.3), shift, math.min(1.0, shift + 0.3)],
      );
      canvas.drawRRect(rrect, Paint()..shader = gradient.createShader(rect));
    }
  }

  @override
  bool shouldRepaint(covariant SkyShimmerPainter old) =>
      (old.progress - progress).abs() > 0.005;
}

/// حالة فراغ وخطأ مرسومة ببساطة، بلا صور خارجية.
class SkyEmptyView extends StatelessWidget {
  const SkyEmptyView(this.message, {super.key, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => SkyStateView(
    message: message,
    icon: Icons.explore_off_outlined,
    tint: SkyPalette.starDust,
    onRetry: onRetry,
  );
}

class SkyErrorView extends StatelessWidget {
  const SkyErrorView(this.message, {super.key, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => SkyStateView(
    message: message,
    icon: Icons.cloud_off_outlined,
    tint: SkyPalette.eventEclipse,
    onRetry: onRetry,
  );
}

class SkyStateView extends StatelessWidget {
  const SkyStateView({
    super.key,
    required this.message,
    required this.icon,
    required this.tint,
    this.onRetry,
  });

  final String message;
  final IconData icon;
  final Color tint;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RepaintBoundary(
              child: SizedBox.square(
                dimension: 120,
                child: CustomPaint(painter: SkyStatePainter(tint)),
              ),
            ),
            const SizedBox(height: 12),
            Icon(icon, color: tint, size: 32),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: NoorColors.sand, fontSize: 15),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                height: skyTouchTarget,
                child: FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: Text(l10n.retry),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class SkyStatePainter extends CustomPainter {
  const SkyStatePainter(this.tint);

  final Color tint;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 8;
    final orbit = Paint()
      ..style = PaintingStyle.stroke
      ..color = tint.withValues(alpha: 0.55)
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, radius, orbit);
    canvas.drawCircle(
      center + Offset(radius * 0.52, -radius * 0.34),
      5,
      Paint()..color = tint,
    );
    canvas.drawLine(
      center - Offset(radius * 0.7, radius * 0.45),
      center + Offset(radius * 0.7, -radius * 0.45),
      orbit,
    );
  }

  @override
  bool shouldRepaint(covariant SkyStatePainter old) => old.tint != tint;
}
