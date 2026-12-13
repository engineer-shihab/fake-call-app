import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tokens.dart';

/// ─────────────────────────────────────────────────────────────
///  ويدجت مشتركة في نظام التصميم.
///  كل حركة هنا implicit (AnimatedScale / AnimatedOpacity / AnimatedSlide)
///  فتبقى خفيفة على Snapdragon 845.
/// ─────────────────────────────────────────────────────────────

/// بطاقة سطح (تحلّ محل اللوحة الرمادية القديمة، نفس الواجهة البرمجية).
class Panel extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  const Panel({super.key, required this.child, this.padding, this.onTap});

  @override
  State<Panel> createState() => _PanelState();
}

class _PanelState extends State<Panel> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.lg);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AnimatedScale(
        scale: _down ? 0.985 : 1.0,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: Container(
          // الإطار الرفيع يُرسم فوق المحتوى حتى لا يغطيه التدرّج
          foregroundDecoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: AppColors.hairline),
          ),
          child: Material(
            color: AppColors.surface2,
            shape: RoundedRectangleBorder(borderRadius: radius),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: BoxDecoration(gradient: AppGradients.card),
              child: InkWell(
                onTap: widget.onTap,
                onHighlightChanged: widget.onTap == null
                    ? null
                    : (v) => setState(() => _down = v),
                child: Padding(
                  padding: widget.padding ??
                      const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// الزر الرئيسي: تدرّج ذهبي + توهّج + انكماش عند اللمس.
class GoldButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;

  const GoldButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 58,
  });

  @override
  State<GoldButton> createState() => _GoldButtonState();
}

class _GoldButtonState extends State<GoldButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final radius = BorderRadius.circular(AppRadii.md + 2);
    return AnimatedScale(
      scale: _down ? 0.97 : 1.0,
      duration: AppMotion.fast,
      curve: AppMotion.curve,
      child: AnimatedOpacity(
        opacity: enabled ? 1.0 : 0.45,
        duration: AppMotion.normal,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: enabled ? AppShadows.goldGlow : const [],
          ),
          child: Material(
            color: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: radius),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: BoxDecoration(
                gradient: AppGradients.gold,
                borderRadius: radius,
              ),
              child: InkWell(
                onTap: widget.onPressed,
                onHighlightChanged:
                    enabled ? (v) => setState(() => _down = v) : null,
                splashColor: const Color(0x22000000),
                highlightColor: Colors.transparent,
                child: SizedBox(
                  height: widget.height,
                  width: double.infinity,
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.icon != null) ...[
                          Icon(widget.icon, size: 22, color: AppColors.onGold),
                          const SizedBox(width: AppSpacing.sm),
                        ],
                        Text(widget.label, style: AppText.button),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// زر الإرسال القديم (نفس الواجهة البرمجية) بالشكل الجديد.
class SendButton extends StatelessWidget {
  final VoidCallback onPressed;
  final String label;
  final IconData? icon;

  const SendButton({
    super.key,
    required this.onPressed,
    this.label = 'إرسال',
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs, bottom: AppSpacing.lg),
      child: GoldButton(label: label, icon: icon, onPressed: onPressed),
    );
  }
}

/// ظهور تدريجي (شفافية + انزلاق خفيف) بتأخير يعتمد على الترتيب.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration step;
  final double dy;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.step = const Duration(milliseconds: 60),
    this.dy = 0.06,
  });

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> {
  bool _shown = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(
      widget.step * widget.index + const Duration(milliseconds: 30),
      () {
        if (mounted) setState(() => _shown = true);
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return widget.child;
    return AnimatedOpacity(
      opacity: _shown ? 1.0 : 0.0,
      duration: AppMotion.slow,
      curve: AppMotion.curve,
      child: AnimatedSlide(
        offset: _shown ? Offset.zero : Offset(0, widget.dy),
        duration: AppMotion.slow,
        curve: AppMotion.curve,
        child: widget.child,
      ),
    );
  }
}

/// شعار التطبيق «طيف»: قرص ذهبي (الحاضر) + حلقة ذهبية خلفه (الصدى) تنفصل عنه بفجوة.
/// مطابق حرفياً لأيقونة المشغّل: الأرقام نفسها في tools/generate_brand_assets.py
/// (إن غيّرت هندسة الشعار هنا غيّرها هناك أيضاً).
/// tile=true: مربع أوبسيديان مستدير بإطار ذهبي رفيع (كالأيقونة). tile=false: الشعار وحده.
class BrandMark extends StatelessWidget {
  final double size;
  final bool tile;
  const BrandMark({super.key, this.size = 48, this.tile = true});

  @override
  Widget build(BuildContext context) {
    final mark = SizedBox(
      width: size,
      height: size,
      child: RepaintBoundary(
        child: CustomPaint(painter: BrandMarkPainter(tile: tile)),
      ),
    );
    if (!tile) return mark;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2ED4AF6A),
            blurRadius: 20,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: mark,
    );
  }
}

class BrandMarkPainter extends CustomPainter {
  final bool tile;
  const BrandMarkPainter({this.tile = true});

  // هندسة الشعار بوحدات مربع الوحدة (0..1) — مطابقة لسكربت الأيقونات.
  static const Offset _discC = Offset(0.411, 0.589);
  static const double _discR = 0.225;
  static const Offset _ringC = Offset(0.561, 0.439);
  static const double _ringR = 0.225;
  static const double _ringW = 0.055;
  static const double _gap = 0.04;
  static const Rect _bbox = Rect.fromLTRB(0.186, 0.1865, 0.8135, 0.814);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final rect = Rect.fromLTWH(0, 0, s, s);

    if (tile) {
      final rr = RRect.fromRectAndRadius(rect, Radius.circular(s * 0.28));
      canvas.drawRRect(
        rr,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(0, -0.5),
            radius: 0.9,
            colors: [Color(0xFF1C1810), Color(0xFF0B0B0F)], // الشعار داكن دائماً (هوية ثابتة)
          ).createShader(rect),
      );
      canvas.drawRRect(
        rr.deflate(0.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x47D4AF6A),
      );
    }

    // بدون المربع نكبّر الشعار ليملأ المساحة.
    final k = tile ? 1.0 : 1.44;
    Offset pt(Offset u) =>
        Offset(s * (0.5 + (u.dx - 0.5) * k), s * (0.5 + (u.dy - 0.5) * k));

    final dc = pt(_discC);
    final rc = pt(_ringC);
    final discR = _discR * s * k;
    final ringR = _ringR * s * k;
    final ringW = _ringW * s * k;
    final gap = _gap * s * k;
    final box = Rect.fromPoints(pt(_bbox.topLeft), pt(_bbox.bottomRight));
    final shader = AppGradients.gold.createShader(box);

    // الحلقة، ثم نمحو منها هالة حول القرص (فجوة) داخل طبقة منفصلة.
    canvas.saveLayer(rect.inflate(s * 0.3), Paint());
    canvas.drawCircle(
      rc,
      ringR,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringW,
    );
    canvas.drawCircle(
      dc,
      discR + gap,
      Paint()..blendMode = BlendMode.clear,
    );
    canvas.restore();

    canvas.drawCircle(dc, discR, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant BrandMarkPainter oldDelegate) =>
      oldDelegate.tile != tile;
}

/// أيقونة داخل مربع مستدير (للصفوف والقوائم).
class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final double size;

  const IconBadge({super.key, required this.icon, this.color, this.size = 42});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.surface3,
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Icon(icon, size: size * 0.5, color: color ?? AppColors.gold),
    );
  }
}

/// عنوان قسم: شريط ذهبي قصير + نص.
class SectionHeader extends StatelessWidget {
  final String title;
  const SectionHeader(this.title, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, AppSpacing.sm, 4, AppSpacing.md),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              gradient: AppGradients.gold,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(title,
              style: AppText.bodyStrong.copyWith(color: AppColors.goldLight)),
        ],
      ),
    );
  }
}

/// زر أيقونة مربع في الترويسة (إعدادات / حذف).
class HeaderIconButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onPressed;
  final String tooltip;
  final bool danger;

  const HeaderIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
    this.danger = false,
  });

  @override
  State<HeaderIconButton> createState() => _HeaderIconButtonState();
}

class _HeaderIconButtonState extends State<HeaderIconButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.md);
    final color = widget.danger ? AppColors.danger : AppColors.gold;
    return Semantics(
      button: true,
      label: widget.tooltip,
      child: AnimatedScale(
        scale: _down ? 0.92 : 1.0,
        duration: AppMotion.fast,
        curve: AppMotion.curve,
        child: Container(
          foregroundDecoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
                color: widget.danger
                    ? const Color(0x4DE5645A)
                    : AppColors.hairlineStrong),
          ),
          child: Material(
            color: AppColors.surface1,
            shape: RoundedRectangleBorder(borderRadius: radius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onPressed,
              onHighlightChanged: (v) => setState(() => _down = v),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(widget.icon, size: 23, color: color),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// عنصر تبويب لشريط الحبة.
class PillTabData {
  final IconData icon;
  final String label;
  const PillTabData(this.icon, this.label);
}

/// شريط تبويب على شكل حبة: المؤشر الذهبي ينزلق مع السحب والنقر
/// (مرتبط بـ TabController.animation فيتبع إصبعك أثناء التمرير بين الصفحات).
/// الترتيب يتبع اتجاه الواجهة: التبويب 0 عند البداية (اليمين في العربية).
class PillTabBar extends StatelessWidget {
  final TabController controller;
  final List<PillTabData> tabs;

  const PillTabBar({super.key, required this.controller, required this.tabs});

  @override
  Widget build(BuildContext context) {
    final n = tabs.length;
    final anim = controller.animation!;
    final outer = BorderRadius.circular(AppRadii.xl);
    final inner = BorderRadius.circular(AppRadii.xl - 6);
    return Container(
      height: 68,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.surface1,
        borderRadius: outer,
        border: Border.all(color: AppColors.hairline),
      ),
      child: AnimatedBuilder(
        animation: anim,
        builder: (context, _) {
          final v = anim.value;
          final x = n <= 1 ? 0.0 : (v / (n - 1)) * 2 - 1;
          return Stack(
            children: [
              Align(
                alignment: AlignmentDirectional(x, 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / n,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: AppGradients.tabIndicator,
                      borderRadius: inner,
                      border: Border.all(color: AppColors.goldBorder),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (int i = 0; i < n; i++)
                    Expanded(
                      child: _PillTab(
                        data: tabs[i],
                        t: (1 - (v - i).abs()).clamp(0.0, 1.0).toDouble(),
                        onTap: () {
                          if (controller.index != i) {
                            HapticFeedback.selectionClick();
                            controller.animateTo(i);
                          }
                        },
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PillTab extends StatelessWidget {
  final PillTabData data;
  final double t; // 0 = غير محدد ... 1 = محدد
  final VoidCallback onTap;

  const _PillTab({required this.data, required this.t, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(AppColors.textMuted, AppColors.goldLight, t)!;
    return Semantics(
      button: true,
      selected: t > 0.5,
      label: data.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(data.icon, size: 22, color: color),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  data.label,
                  maxLines: 1,
                  style: AppText.label.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ═════════════════════════════════════════════════════════════
///  المرحلة B — عناصر مشتركة للنماذج والصفوف
/// ═════════════════════════════════════════════════════════════

/// حقل نص بتصميم الهوية: أيقونة + حقل بلا إطار، وتظهر لمسة ذهبية خفيفة عند التركيز.
/// يوضع داخل Panel(padding: EdgeInsets.zero) وتفصل بين الحقول Divider.
class FieldRow extends StatefulWidget {
  final TextEditingController controller;
  final IconData icon;
  final String hint;
  final TextInputType? keyboardType;

  /// حقول الأرقام: اتجاه LTR ومحاذاة لليمين.
  final bool ltr;
  final TextStyle? style;
  final int minLines;
  final int maxLines;
  final Widget? trailing;

  const FieldRow({
    super.key,
    required this.controller,
    required this.icon,
    required this.hint,
    this.keyboardType,
    this.ltr = false,
    this.style,
    this.minLines = 1,
    this.maxLines = 1,
    this.trailing,
  });

  @override
  State<FieldRow> createState() => _FieldRowState();
}

class _FieldRowState extends State<FieldRow> {
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focus.hasFocus;
    final multi = widget.maxLines != 1;

    Widget field = TextField(
      controller: widget.controller,
      focusNode: _focus,
      keyboardType: widget.keyboardType,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      textAlign: widget.ltr ? TextAlign.right : TextAlign.start,
      style: widget.style ?? AppText.body,
      decoration: InputDecoration(
        hintText: widget.hint,
        hintStyle: AppText.body.copyWith(color: AppColors.textFaint),
        border: InputBorder.none,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
      ),
    );
    if (widget.ltr) {
      field = Directionality(textDirection: TextDirection.ltr, child: field);
    }

    return AnimatedContainer(
      duration: AppMotion.normal,
      curve: AppMotion.curve,
      color: focused ? AppColors.goldWashSoft : Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        crossAxisAlignment:
            multi ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Padding(
            padding: EdgeInsets.only(top: multi ? 16 : 0),
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(
                  end: focused ? AppColors.gold : AppColors.textMuted),
              duration: AppMotion.normal,
              builder: (context, color, _) =>
                  Icon(widget.icon, size: 22, color: color),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(child: field),
          if (widget.trailing != null) ...[
            const SizedBox(width: AppSpacing.sm),
            widget.trailing!,
          ],
        ],
      ),
    );
  }
}

/// محتوى صف اختيار موحّد: أيقونة في IconBadge + عنوان + قيمة + سهم.
/// يوضع داخل Panel(onTap: ...) أو داخل TapRow.
/// للصف غير التفاعلي: enabled=false و showChevron=false.
class SelectionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? value;

  /// قيمة افتراضية باهتة (مثل «غير محدد»).
  final bool valueIsPlaceholder;
  final bool enabled;
  final bool showChevron;
  final Widget? trailing;

  const SelectionRow({
    super.key,
    required this.icon,
    required this.title,
    this.value,
    this.valueIsPlaceholder = false,
    this.enabled = true,
    this.showChevron = true,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final Color valueColor = !enabled
        ? AppColors.textMuted
        : (valueIsPlaceholder ? AppColors.textFaint : AppColors.goldLight);
    return Row(
      children: [
        IconBadge(
          icon: icon,
          color: enabled ? null : AppColors.textFaint,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.bodyStrong.copyWith(
                    color: enabled ? AppColors.text : AppColors.textMuted),
              ),
              if (value != null)
                Text(
                  value!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.body.copyWith(color: valueColor),
                ),
            ],
          ),
        ),
        if (trailing != null)
          trailing!
        else if (showChevron)
          Icon(Icons.chevron_left_rounded,
              size: 26, color: AppColors.textFaint),
      ],
    );
  }
}

/// صف قابل للّمس داخل لوحة مجمّعة (Panel بلا حشو): تموّج + حشو موحّد.
class TapRow extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget child;

  const TapRow({super.key, required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: child,
      ),
    );
  }
}

/// صف مفتاح تشغيل/إيقاف (الاهتزاز مثلاً). لمس الصف كله يبدّل المفتاح.
class SwitchRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const SwitchRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return TapRow(
      onTap: () => onChanged(!value),
      child: SelectionRow(
        icon: icon,
        title: title,
        value: subtitle,
        trailing: Switch(value: value, onChanged: onChanged),
      ),
    );
  }
}

/// خيار ثنائي (بديل RadioListTile): المؤشر الذهبي ينزلق بين الخيارين (AnimatedAlign).
/// firstSelected=true يعني الخيار الأول (عند البداية: يمين في العربية).
class SegmentedTwo extends StatelessWidget {
  final String firstLabel;
  final String secondLabel;
  final IconData? firstIcon;
  final IconData? secondIcon;
  final bool firstSelected;
  final ValueChanged<bool> onChanged;

  const SegmentedTwo({
    super.key,
    required this.firstLabel,
    required this.secondLabel,
    required this.firstSelected,
    required this.onChanged,
    this.firstIcon,
    this.secondIcon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 58,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface1,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: AppMotion.normal,
            curve: AppMotion.curve,
            alignment: firstSelected
                ? AlignmentDirectional.centerStart
                : AlignmentDirectional.centerEnd,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: AppGradients.tabIndicator,
                  borderRadius: BorderRadius.circular(AppRadii.lg - 4),
                  border: Border.all(color: AppColors.goldBorder),
                ),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: _SegItem(
                  label: firstLabel,
                  icon: firstIcon,
                  selected: firstSelected,
                  onTap: () {
                    if (!firstSelected) {
                      HapticFeedback.selectionClick();
                      onChanged(true);
                    }
                  },
                ),
              ),
              Expanded(
                child: _SegItem(
                  label: secondLabel,
                  icon: secondIcon,
                  selected: !firstSelected,
                  onTap: () {
                    if (firstSelected) {
                      HapticFeedback.selectionClick();
                      onChanged(false);
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SegItem extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _SegItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(
                end: selected ? AppColors.goldLight : AppColors.textMuted),
            duration: AppMotion.normal,
            builder: (context, color, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: color),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.bodyStrong.copyWith(color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// حبة اختيار صغيرة تفتح قائمة منسدلة (لنوع الرقم مثلاً).
class PillSelect<T> extends StatelessWidget {
  final T value;
  final List<T> options;
  final ValueChanged<T> onChanged;
  final String Function(T)? labelOf;

  const PillSelect({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.labelOf,
  });

  String _label(T o) => labelOf != null ? labelOf!(o) : o.toString();

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      initialValue: value,
      onSelected: onChanged,
      position: PopupMenuPosition.under,
      itemBuilder: (context) => [
        for (final o in options)
          PopupMenuItem<T>(value: o, child: Text(_label(o))),
      ],
      child: Container(
        height: 40,
        padding: const EdgeInsets.only(
            right: AppSpacing.md, left: AppSpacing.sm),
        decoration: BoxDecoration(
          color: AppColors.surface3,
          borderRadius: BorderRadius.circular(AppRadii.sm),
          border: Border.all(color: AppColors.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_label(value),
                style: AppText.bodyStrong
                    .copyWith(color: AppColors.goldLight)),
            const SizedBox(width: 2),
            Icon(Icons.keyboard_arrow_down_rounded,
                size: 22, color: AppColors.gold),
          ],
        ),
      ),
    );
  }
}

/// ورقة سفلية لاختيار قيمة واحدة من قائمة (تستعمل ثيم bottomSheet الحالي).
/// تُرجع null إن أُغلقت دون اختيار.
Future<T?> showOptionSheet<T>({
  required BuildContext context,
  required String title,
  required List<T> options,
  required T selected,
  String Function(T)? labelOf,
}) {
  String label(T o) => labelOf != null ? labelOf(o) : o.toString();
  return showAppSheet<T>(
    context: context,
    title: title,
    options: [
      for (final o in options)
        AppSheetOption<T>(label: label(o), value: o, selected: o == selected),
    ],
  );
}

/// إظهار/إخفاء عنصر شرطي بحركة ناعمة (تغيّر الارتفاع + تلاشي).
class AnimatedReveal extends StatelessWidget {
  final bool show;
  final Widget child;

  const AnimatedReveal({super.key, required this.show, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: AppMotion.normal,
      curve: AppMotion.curve,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: AppMotion.normal,
        switchInCurve: AppMotion.curve,
        switchOutCurve: Curves.easeIn,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          fit: StackFit.passthrough,
          children: [...previous, if (current != null) current],
        ),
        child: show
            ? KeyedSubtree(key: const ValueKey<bool>(true), child: child)
            : const SizedBox(
                key: ValueKey<bool>(false), width: double.infinity),
      ),
    );
  }
}

/// حالة فارغة: رسم + عنوان + نص دافئ، بظهور متدرّج خفيف.
class EmptyState extends StatelessWidget {
  final Widget illustration;
  final String title;
  final String message;

  const EmptyState({
    super.key,
    required this.illustration,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.huge, vertical: AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FadeSlideIn(index: 0, child: ExcludeSemantics(child: illustration)),
              const SizedBox(height: AppSpacing.xl),
              FadeSlideIn(
                index: 1,
                child: Text(title,
                    textAlign: TextAlign.center, style: AppText.title),
              ),
              const SizedBox(height: AppSpacing.sm),
              FadeSlideIn(
                index: 2,
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: AppText.body.copyWith(color: AppColors.textMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ═════════════════════════════════════════════════════════════
///  المرحلة C — الإعدادات والحوارات والأوراق السفلية
/// ═════════════════════════════════════════════════════════════

/// صف إعداد: أيقونة + عنوان + وصف متعدد الأسطر + عنصر نهائي (مفتاح/شارة/قيمة).
/// يوضع داخل Panel(padding: EdgeInsets.zero) وتفصل بين الصفوف Divider.
/// onTap=null ⇒ صف معلومات غير تفاعلي.
class SettingRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? iconColor;
  final bool showChevron;

  const SettingRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.iconColor,
    this.showChevron = true,
  });

  @override
  Widget build(BuildContext context) {
    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        IconBadge(icon: icon, color: iconColor),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: AppText.bodyStrong),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(subtitle!, style: AppText.caption),
                ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: AppSpacing.md),
          trailing!,
        ] else if (onTap != null && showChevron)
          Icon(Icons.chevron_left_rounded,
              size: 26, color: AppColors.textFaint),
      ],
    );
    if (onTap == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: content,
      );
    }
    return TapRow(onTap: onTap, child: content);
  }
}

/// صف مفتاح تشغيل/إيقاف مع وصف طويل متعدد الأسطر (لمس الصف يبدّل المفتاح).
class SettingSwitchRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const SettingSwitchRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return SettingRow(
      icon: icon,
      title: title,
      subtitle: subtitle,
      onTap: () => onChanged(!value),
      trailing: Switch(value: value, onChanged: onChanged),
    );
  }
}

/// شارة حالة (مفعّل / يحتاج تفعيل): نص وأيقونة معاً، فلا يعتمد المعنى على اللون وحده.
class StatusBadge extends StatelessWidget {
  final bool ok;
  final String okLabel;
  final String badLabel;

  const StatusBadge({
    super.key,
    required this.ok,
    this.okLabel = 'مفعّل',
    this.badLabel = 'غير مفعّل',
  });

  @override
  Widget build(BuildContext context) {
    final color = ok ? AppColors.success : AppColors.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.38)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
            size: 15,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            ok ? okLabel : badLabel,
            style: AppText.label.copyWith(color: color, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

// ── الحوارات ───────────────────────────────────────────────────

/// نبرة الحوار: تحدد لون الأيقونة العلوية.
enum AppDialogTone { normal, warning, danger }

/// نوع الزر: primary (ذهبي) / destructive (أحمر) / secondary (إطار ذهبي) / quiet (نص خافت).
enum AppDialogActionKind { primary, secondary, quiet, destructive }

/// زر في حوار. إن كان onTap فارغاً يُغلق الحوار ويُرجع [value].
/// إن وُجد onTap فهو المسؤول عن إغلاق الحوار (Navigator.pop) بنفسه.
class AppDialogAction {
  final String label;
  final AppDialogActionKind kind;
  final Object? value;
  final void Function(BuildContext context)? onTap;

  const AppDialogAction({
    required this.label,
    this.kind = AppDialogActionKind.secondary,
    this.value,
    this.onTap,
  });
}

/// حوار موحّد بهوية التطبيق. الأزرار تُرتّب تلقائياً: الرئيسي/الحذف أولاً (عند البداية)،
/// ثم الثانوي، ثم الخافت. زران ⇒ بجانب بعضهما، أكثر ⇒ فوق بعضها بعرض كامل.
/// المحتوى الطويل قابل للتمرير. يُرجع ما يُرجعه الزر الذي ضُغط (أو null عند الإغلاق).
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required String title,
  required List<AppDialogAction> actions,
  IconData? icon,
  AppDialogTone tone = AppDialogTone.normal,
  String? message,
  TextAlign messageAlign = TextAlign.start,
  Widget? content,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (ctx) => _AppDialog(
      icon: icon,
      tone: tone,
      title: title,
      message: message,
      messageAlign: messageAlign,
      content: content,
      actions: actions,
    ),
  );
}

class _AppDialog extends StatelessWidget {
  final IconData? icon;
  final AppDialogTone tone;
  final String title;
  final String? message;
  final TextAlign messageAlign;
  final Widget? content;
  final List<AppDialogAction> actions;

  const _AppDialog({
    required this.icon,
    required this.tone,
    required this.title,
    required this.message,
    required this.messageAlign,
    required this.content,
    required this.actions,
  });

  static int _rank(AppDialogActionKind k) {
    switch (k) {
      case AppDialogActionKind.primary:
      case AppDialogActionKind.destructive:
        return 0;
      case AppDialogActionKind.secondary:
        return 1;
      case AppDialogActionKind.quiet:
        return 2;
    }
  }

  void _run(BuildContext ctx, AppDialogAction a) {
    if (a.onTap != null) {
      a.onTap!(ctx);
    } else {
      Navigator.of(ctx).pop(a.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color accent;
    switch (tone) {
      case AppDialogTone.normal:
        accent = AppColors.gold;
      case AppDialogTone.warning:
        accent = AppColors.warning;
      case AppDialogTone.danger:
        accent = AppColors.danger;
    }

    final Widget? body = content ??
        (message == null
            ? null
            : Text(
                message!,
                textAlign: messageAlign,
                style: AppText.body
                    .copyWith(color: AppColors.textSoft, height: 1.8),
              ));

    final sorted = <AppDialogAction>[
      for (int r = 0; r < 3; r++)
        ...actions.where((a) => _rank(a.kind) == r),
    ];
    Widget btn(AppDialogAction a) => _DialogButton(
          label: a.label,
          kind: a.kind,
          onTap: () => _run(context, a),
        );

    final Widget actionBar;
    if (sorted.length == 2) {
      actionBar = Row(
        children: [
          Expanded(child: btn(sorted[0])),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: btn(sorted[1])),
        ],
      );
    } else {
      actionBar = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < sorted.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            btn(sorted[i]),
          ],
        ],
      );
    }

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl, vertical: AppSpacing.xxl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl, AppSpacing.xxl, AppSpacing.xl, AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (icon != null) ...[
                Center(
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent.withValues(alpha: 0.12),
                      border: Border.all(color: accent.withValues(alpha: 0.32)),
                    ),
                    child: Icon(icon, size: 28, color: accent),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              Text(title, textAlign: TextAlign.center, style: AppText.title),
              if (body != null) ...[
                const SizedBox(height: AppSpacing.md),
                Flexible(child: SingleChildScrollView(child: body)),
              ],
              const SizedBox(height: AppSpacing.xl),
              actionBar,
            ],
          ),
        ),
      ),
    );
  }
}

class _DialogButton extends StatelessWidget {
  final String label;
  final AppDialogActionKind kind;
  final VoidCallback onTap;

  const _DialogButton({
    required this.label,
    required this.kind,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.md);
    final BoxDecoration? deco;
    final Color fg;
    switch (kind) {
      case AppDialogActionKind.primary:
        deco = BoxDecoration(gradient: AppGradients.gold, borderRadius: radius);
        fg = AppColors.onGold;
      case AppDialogActionKind.destructive:
        deco = BoxDecoration(color: AppColors.danger, borderRadius: radius);
        fg = const Color(0xFF1A0A08);
      case AppDialogActionKind.secondary:
        deco = BoxDecoration(
          color: AppColors.surface3,
          borderRadius: radius,
          border: Border.all(color: AppColors.goldBorder),
        );
        fg = AppColors.goldLight;
      case AppDialogActionKind.quiet:
        deco = null;
        fg = AppColors.textMuted;
    }
    final solid = kind == AppDialogActionKind.primary ||
        kind == AppDialogActionKind.destructive;
    return Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: radius),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: deco,
        child: InkWell(
          onTap: onTap,
          splashColor: solid ? const Color(0x22000000) : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 50),
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Center(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: AppText.bodyStrong.copyWith(
                    color: fg,
                    fontWeight: solid ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// نص تحذيري طويل بنقاط: مقدمة + نقاط بمحاذاة معلّقة + خاتمة مميّزة.
/// ارتفاع السطر سخيّ (1.8) لراحة القراءة العربية.
class AppBulletList extends StatelessWidget {
  final String? intro;
  final List<String> items;
  final String? outro;

  const AppBulletList({super.key, this.intro, required this.items, this.outro});

  @override
  Widget build(BuildContext context) {
    final bodyStyle =
        AppText.body.copyWith(color: AppColors.textSoft, height: 1.8);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (intro != null) Text(intro!, style: AppText.bodyStrong.copyWith(height: 1.8)),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 11),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle, color: AppColors.gold),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Text(item, style: bodyStyle)),
              ],
            ),
          ),
        if (outro != null)
          Container(
            margin: const EdgeInsets.only(top: AppSpacing.lg),
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md + 2, vertical: AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.goldWashSoft,
              borderRadius: BorderRadius.circular(AppRadii.sm),
              border: Border.all(color: AppColors.goldBorder),
            ),
            child: Text(
              outro!,
              style: AppText.bodyStrong
                  .copyWith(color: AppColors.goldLight, height: 1.8),
            ),
          ),
      ],
    );
  }
}

/// خطوة مرقّمة (دائرة ذهبية + نص).
class AppStepText extends StatelessWidget {
  final int number;
  final String text;

  const AppStepText({super.key, required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          margin: const EdgeInsets.only(top: 0),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.goldWash,
            border: Border.all(color: AppColors.goldBorder),
          ),
          child: Text(
            '$number',
            style: AppText.label.copyWith(color: AppColors.goldLight, height: 1.2),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 0),
            child: Text(
              text,
              style: AppText.body.copyWith(color: AppColors.textSoft, height: 1.8),
            ),
          ),
        ),
      ],
    );
  }
}

/// ملاحظة صغيرة ملوّنة (معلومة / تحذير) داخل الحوار.
class AppNote extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool warning;

  const AppNote({
    super.key,
    required this.icon,
    required this.text,
    this.warning = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = warning ? AppColors.warning : AppColors.gold;
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md + 2, vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadii.sm),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              text,
              style: AppText.bodyStrong.copyWith(height: 1.7),
            ),
          ),
        ],
      ),
    );
  }
}

/// حقل نص للحوارات (بإطار، تركيز ذهبي).
class AppInputField extends StatelessWidget {
  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboardType;

  const AppInputField({
    super.key,
    required this.controller,
    this.hint,
    this.keyboardType,
  });

  OutlineInputBorder _border(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        borderSide: BorderSide(color: c, width: w),
      );

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: AppText.body,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppText.body.copyWith(color: AppColors.textFaint),
        filled: true,
        fillColor: AppColors.surface3,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: _border(AppColors.hairlineStrong),
        enabledBorder: _border(AppColors.hairlineStrong),
        focusedBorder: _border(AppColors.gold, 1.5),
      ),
    );
  }
}

// ── الأوراق السفلية ────────────────────────────────────────────

/// خيار في ورقة سفلية. icon اختياري (ورقة الإجراءات)، وselected لورقة الاختيار.
class AppSheetOption<T> {
  final String label;
  final T value;
  final IconData? icon;
  final String? subtitle;
  final bool destructive;
  final bool selected;

  const AppSheetOption({
    required this.label,
    required this.value,
    this.icon,
    this.subtitle,
    this.destructive = false,
    this.selected = false,
  });
}

/// ورقة سفلية موحّدة: عنوان + صفوف خيارات. تُرجع قيمة الخيار أو null عند الإغلاق.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required String title,
  required List<AppSheetOption<T>> options,
}) {
  return showModalBottomSheet<T>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.sm),
            child: Text(title, style: AppText.title),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              children: [
                for (final o in options)
                  _SheetOptionRow(
                    label: o.label,
                    subtitle: o.subtitle,
                    icon: o.icon,
                    destructive: o.destructive,
                    selected: o.selected,
                    onTap: () => Navigator.pop(ctx, o.value),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _SheetOptionRow extends StatelessWidget {
  final String label;
  final String? subtitle;
  final IconData? icon;
  final bool destructive;
  final bool selected;
  final VoidCallback onTap;

  const _SheetOptionRow({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.destructive,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color textColor = destructive
        ? AppColors.danger
        : (selected ? AppColors.goldLight : AppColors.text);
    return Material(
      color: selected ? AppColors.goldWashSoft : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl, vertical: AppSpacing.sm + 2),
            child: Row(
              children: [
                if (icon != null) ...[
                  IconBadge(
                    icon: icon!,
                    size: 40,
                    color: destructive ? AppColors.danger : null,
                  ),
                  const SizedBox(width: 14),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: AppText.body.copyWith(
                          color: textColor,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                      if (subtitle != null)
                        Text(subtitle!, style: AppText.caption),
                    ],
                  ),
                ),
                if (selected)
                  Icon(Icons.check_rounded, color: AppColors.gold),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
