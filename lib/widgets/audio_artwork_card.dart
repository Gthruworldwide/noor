import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/surah_names.dart';
import '../core/surah_names_en.dart';
import '../core/theme/noor_theme.dart';

/// زخرفة هندسية إسلامية خفيفة تُرسم فوق خلفية الغلاف الفني.
class IslamicPatternPainter extends CustomPainter {
  const IslamicPatternPainter({
    this.color = NoorColors.gold,
    this.opacity = 0.14,
    this.cell = 46,
  });

  final Color color;
  final double opacity;
  final double cell;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || cell <= 0) return;
    final stroke = Paint()
      ..color = color.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    final fill = Paint()
      ..color = color.withValues(alpha: opacity * 0.35)
      ..style = PaintingStyle.fill;

    var row = 0;
    for (double y = -cell; y < size.height + cell; y += cell * 0.86) {
      final offset = row.isEven ? 0.0 : cell / 2;
      for (double x = -cell + offset; x < size.width + cell; x += cell) {
        final center = Offset(x + cell / 2, y + cell / 2);
        _drawEightPointStar(canvas, center, cell * 0.34, stroke, fill);
        canvas.drawCircle(center, cell * 0.1, stroke);
      }
      row++;
    }
  }

  void _drawEightPointStar(
    Canvas canvas,
    Offset center,
    double radius,
    Paint stroke,
    Paint fill,
  ) {
    for (final rotation in const [0.0, math.pi / 4]) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final angle = rotation + i * math.pi / 2;
        final point = Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        );
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      path.close();
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant IslamicPatternPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.opacity != opacity ||
      oldDelegate.cell != cell;
}

/// موجات صوتية متحركة تعمل أثناء التشغيل وتتوقف عند الإيقاف المؤقت.
class AnimatedAudioBars extends StatefulWidget {
  const AnimatedAudioBars({
    super.key,
    required this.playing,
    this.barCount = 5,
    this.height = 26,
    this.barWidth = 4,
    this.color,
  });

  final bool playing;
  final int barCount;
  final double height;
  final double barWidth;
  final Color? color;

  @override
  State<AnimatedAudioBars> createState() => _AnimatedAudioBarsState();
}

class _AnimatedAudioBarsState extends State<AnimatedAudioBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.playing) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant AnimatedAudioBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playing && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.playing && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final barColor = widget.color ?? NoorColors.gold;
    return SizedBox(
      height: widget.height,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          return Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < widget.barCount; i++) ...[
                if (i > 0) const SizedBox(width: 3),
                Container(
                  width: widget.barWidth,
                  height: widget.playing
                      ? widget.height *
                            (0.3 +
                                0.7 *
                                    ((math.sin(t * 2 * math.pi + i * 1.25) +
                                            1) /
                                        2))
                      : widget.height * 0.25,
                  decoration: BoxDecoration(
                    color: barColor,
                    borderRadius: BorderRadius.circular(widget.barWidth),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// شارة «بث مباشر» النابضة أثناء تشغيل الراديو.
class PulsingLiveBadge extends StatefulWidget {
  const PulsingLiveBadge({super.key, required this.active});

  final bool active;

  @override
  State<PulsingLiveBadge> createState() => _PulsingLiveBadgeState();
}

class _PulsingLiveBadgeState extends State<PulsingLiveBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) {
      _controller.repeat(reverse: true);
    } else {
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant PulsingLiveBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.active) {
      _controller.stop();
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Opacity(
        opacity: widget.active ? 0.55 + 0.45 * _controller.value : 1,
        child: child,
      ),
      child: Container(
        key: const Key('live-badge'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: scheme.error,
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: scheme.onError,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'بث مباشر',
              style: TextStyle(
                color: scheme.onError,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// غلاف مصغّر يُستخدم في المشغّل المصغّر وقوائم التشغيل.
class AudioArtworkThumbnail extends StatelessWidget {
  const AudioArtworkThumbnail({
    super.key,
    required this.isRadio,
    this.surahNumber,
    this.size = 44,
  });

  final bool isRadio;
  final int? surahNumber;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isRadio
              ? const [NoorColors.teal, NoorColors.night]
              : const [NoorColors.nightRaised, NoorColors.nightDeep],
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: IslamicPatternPainter(
              cell: math.max(14, size * 0.4),
              opacity: 0.18,
            ),
          ),
          Center(
            child: Icon(
              isRadio ? Icons.podcasts_rounded : Icons.menu_book_rounded,
              size: size * 0.48,
              color: NoorColors.goldLight,
            ),
          ),
        ],
      ),
    );
  }
}

/// بطاقة غلاف فنية مربعة بزوايا دائرية وظل ناعم وخلفية متدرجة بهوية نور.
class AudioArtworkCard extends StatelessWidget {
  const AudioArtworkCard({
    super.key,
    required this.title,
    required this.playing,
    this.isRadio = false,
    this.surahNumber,
    this.subtitle,
    this.imageUrl,
    this.dataSaver = true,
    this.buffering = false,
  });

  /// عنوان الغلاف (اسم السورة أو الإذاعة أو نص العنصر الحالي).
  final String title;

  /// هل الصوت قيد التشغيل الآن (يشغّل الموجات والشارة النابضة).
  final bool playing;

  final bool isRadio;

  /// رقم السورة عند تشغيل القرآن؛ يُستخدم لجلب النوع وعدد الآيات.
  final int? surahNumber;

  /// نص إضافي اختياري عند عدم توفر بيانات سورة.
  final String? subtitle;

  /// صورة اختيارية تُجلب فقط عند تعطيل توفير البيانات.
  final String? imageUrl;

  /// عند التفعيل لا يُنشأ أي طلب شبكة للصورة.
  final bool dataSaver;

  final bool buffering;

  bool get _showRemoteImage {
    final url = imageUrl?.trim() ?? '';
    return !dataSaver &&
        url.startsWith('https://') &&
        url.length > 'https://'.length;
  }

  @override
  Widget build(BuildContext context) {
    final isEn = Localizations.maybeLocaleOf(context)?.languageCode == 'en';
    final surah = surahNumber;
    final hasSurah = !isRadio && surah != null && surah >= 1 && surah <= 114;
    final displayTitle = hasSurah
        ? (isEn ? surahNameEnDisplay(surah) : surahNameAr(surah))
        : title;
    final metaParts = <String>[];
    if (hasSurah) {
      final count = surahAyahCount(surah);
      final revelation = _revelationLabel(surahRevelationType(surah), isEn);
      if (revelation.isNotEmpty) metaParts.add(revelation);
      if (count > 0) metaParts.add(_ayahCountLabel(count, isEn));
    } else if (subtitle != null && subtitle!.trim().isNotEmpty) {
      metaParts.add(subtitle!.trim());
    }
    final meta = metaParts.join(' · ');

    return Semantics(
      label: isRadio
          ? 'غلاف الإذاعة: $displayTitle'
          : (hasSurah ? 'غلاف السورة: $displayTitle' : displayTitle),
      child: AspectRatio(
        aspectRatio: 1,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 26,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = constraints.maxWidth;
              final titleSize = (maxWidth * 0.115).clamp(20.0, 38.0);
              final metaSize = (maxWidth * 0.045).clamp(12.0, 15.0);
              return Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isRadio
                            ? const [
                                NoorColors.teal,
                                Color(0xFF0B3B4B),
                                NoorColors.nightDeep,
                              ]
                            : const [
                                NoorColors.nightRaised,
                                NoorColors.night,
                                NoorColors.nightDeep,
                              ],
                      ),
                    ),
                  ),
                  CustomPaint(
                    painter: IslamicPatternPainter(
                      cell: (maxWidth * 0.16).clamp(32.0, 60.0),
                    ),
                  ),
                  if (_showRemoteImage)
                    Positioned.fill(
                      child: Image.network(
                        imageUrl!.trim(),
                        key: const Key('audio-artwork-network-image'),
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            const SizedBox.shrink(),
                        loadingBuilder: (context, child, progress) =>
                            progress == null ? child : const SizedBox.shrink(),
                      ),
                    ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.04),
                            Colors.black.withValues(
                              alpha: _showRemoteImage ? 0.58 : 0.22,
                            ),
                          ],
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(maxWidth * 0.075),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (hasSurah)
                              Text(
                                displayTitle,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: NoorText.quranFont,
                                  fontSize: titleSize,
                                  height: 1.75,
                                  fontWeight: FontWeight.w600,
                                  color: NoorColors.sand,
                                  shadows: const [
                                    Shadow(
                                      color: Colors.black54,
                                      blurRadius: 10,
                                    ),
                                  ],
                                ),
                              )
                            else if (isRadio)
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: maxWidth * 0.28,
                                    height: maxWidth * 0.28,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.black.withValues(
                                        alpha: 0.18,
                                      ),
                                      border: Border.all(
                                        color: NoorColors.goldLight.withValues(
                                          alpha: 0.75,
                                        ),
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.podcasts_rounded,
                                      size: maxWidth * 0.14,
                                      color: NoorColors.goldLight,
                                    ),
                                  ),
                                  SizedBox(height: maxWidth * 0.05),
                                  Text(
                                    displayTitle,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: NoorText.quranFont,
                                      fontSize: (maxWidth * 0.09).clamp(
                                        18.0,
                                        28.0,
                                      ),
                                      height: 1.7,
                                      color: NoorColors.sand,
                                    ),
                                  ),
                                ],
                              )
                            else
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.headphones_rounded,
                                    size: maxWidth * 0.18,
                                    color: NoorColors.goldLight,
                                  ),
                                  SizedBox(height: maxWidth * 0.04),
                                  Text(
                                    displayTitle,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: titleSize * 0.62,
                                      fontWeight: FontWeight.w700,
                                      color: NoorColors.sand,
                                    ),
                                  ),
                                ],
                              ),
                            if (meta.isNotEmpty) ...[
                              SizedBox(height: maxWidth * 0.028),
                              Text(
                                meta,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: metaSize,
                                  fontWeight: FontWeight.w600,
                                  color: NoorColors.parchment.withValues(
                                    alpha: 0.88,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (isRadio)
                    PositionedDirectional(
                      top: 12,
                      start: 12,
                      child: PulsingLiveBadge(active: playing),
                    ),
                  PositionedDirectional(
                    bottom: 12,
                    end: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedAudioBars(playing: playing, height: 20),
                          if (buffering) ...[
                            const SizedBox(width: 8),
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: NoorColors.goldLight,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  static String _revelationLabel(String type, bool isEn) {
    if (type == 'Meccan') return isEn ? 'Meccan' : 'مكية';
    if (type == 'Medinan') return isEn ? 'Medinan' : 'مدنية';
    return type;
  }

  static String _ayahCountLabel(int count, bool isEn) {
    if (isEn) return count == 1 ? '1 verse' : '$count verses';
    if (count == 1) return 'آية';
    if (count == 2) return 'آيتان';
    final isPlural = count >= 3 && count <= 10;
    return '$count ${isPlural ? 'آيات' : 'آية'}';
  }
}
