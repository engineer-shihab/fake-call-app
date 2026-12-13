import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../models.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../services/trash_service.dart';
import '../templates.dart';
import '../theme.dart';
import 'trash_screen.dart';

class ScheduleTab extends StatefulWidget {
  const ScheduleTab({super.key});

  @override
  State<ScheduleTab> createState() => ScheduleTabState();
}

class ScheduleTabState extends State<ScheduleTab> {
  List<ScheduledItem> _items = [];
  int _trashCount = 0;

  /// لا نعرض الحالة الفارغة قبل انتهاء أول تحميل (حتى لا تومض).
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    final items = await StorageService.instance.loadItems();
    final trash = await TrashService.count();
    if (mounted) {
      setState(() {
        _items = items;
        _trashCount = trash;
        _loaded = true;
      });
    }
  }

  /// حذف عنصر: ينتقل إلى سلة المحذوفات ويُلغى إنذاره الأصلي (قابل للاسترجاع).
  Future<void> _delete(ScheduledItem item) async {
    setState(() => _items.removeWhere((e) => e.id == item.id));
    try {
      await TrashService.add(item);
      await StorageService.instance.removeItem(item.id);
      await NotificationService.instance.cancelItem(item.id);
    } catch (_) {}
    await reload();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: const Text('نُقل إلى سلة المحذوفات'),
        action: SnackBarAction(
          label: 'تراجع',
          onPressed: () async {
            await TrashService.restore(item.id);
            await reload();
          },
        ),
      ));
  }

  Future<void> _openTrash() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const TrashScreen()));
    await reload();
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (!_loaded) {
      body = const SizedBox.shrink(key: ValueKey<String>('loading'));
    } else if (_items.isEmpty) {
      body = const _EmptySchedule(key: ValueKey<String>('empty'));
    } else {
      body = _buildList(key: const ValueKey<String>('list'));
    }
    return Column(
      children: [
        if (_loaded && (_items.isNotEmpty || _trashCount > 0))
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _items.isEmpty ? '' : '${_items.length} عنصر مجدول',
                    style: AppText.caption,
                  ),
                ),
                _TrashButton(count: _trashCount, onTap: _openTrash),
              ],
            ),
          ),
        Expanded(
          child: AnimatedSwitcher(
            duration: AppMotion.normal,
            switchInCurve: AppMotion.curve,
            child: body,
          ),
        ),
      ],
    );
  }

  Widget _buildList({Key? key}) {
    final dateFmt = DateFormat('yyyy/M/d', 'ar');
    final timeFmt = DateFormat('hh:mm a', 'ar');
    final now = DateTime.now();

    return ListView.builder(
      key: key,
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, AppSpacing.xxl),
      itemCount: _items.length,
      itemBuilder: (context, i) {
        final item = _items[i];
        final row = _ScheduleRow(
          item: item,
          dateFmt: dateFmt,
          timeFmt: timeFmt,
          upcoming: item.time.isAfter(now),
          onDelete: () => _delete(item),
        );
        // أول 10 صفوف فقط تدخل بحركة متدرّجة (التأخير مسقوف بـ 10 × 60ms)
        if (i >= 10) return row;
        return FadeSlideIn(index: i, child: row);
      },
    );
  }
}

/// زر فتح سلة المحذوفات مع عدّاد.
class _TrashButton extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  const _TrashButton({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: StadiumBorder(side: BorderSide(color: AppColors.hairline)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.delete_outline_rounded,
                  size: 16, color: AppColors.goldLight),
              const SizedBox(width: 6),
              Text(count > 0 ? 'سلة المحذوفات ($count)' : 'سلة المحذوفات',
                  style: AppText.caption.copyWith(color: AppColors.goldLight)),
            ],
          ),
        ),
      ),
    );
  }
}

/// صف عنصر مجدول: أيقونة النوع + الاسم + (الرقم أو نص الرسالة) + الوقت والتاريخ.
class _ScheduleRow extends StatelessWidget {
  final ScheduledItem item;
  final DateFormat dateFmt;
  final DateFormat timeFmt;
  final bool upcoming;
  final VoidCallback onDelete;

  const _ScheduleRow({
    required this.item,
    required this.dateFmt,
    required this.timeFmt,
    required this.upcoming,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isCall = item.type == ItemType.call;
    final base = isCall
        ? 'مكالمة'
        : (item.inbox ? 'رسالة واردة' : 'رسالة مرسلة');
    final tag =
        item.repeatDays > 0 ? '$base · ${repeatLabel(item.repeatDays)}' : base;

    return Panel(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg, vertical: AppSpacing.md + 2),
      child: Row(
        children: [
          IconBadge(
            icon: isCall ? Icons.call_rounded : Icons.sms_rounded,
            color: isCall ? AppColors.gold : AppColors.goldLight,
            size: 46,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.bodyStrong,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _TypeTag(tag),
                  ],
                ),
                if (isCall)
                  Text(
                    item.number,
                    textDirection: TextDirection.ltr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption,
                  )
                else
                  Text(
                    item.message,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption,
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                timeFmt.format(item.time),
                style: AppText.bodyStrong.copyWith(
                    color:
                        upcoming ? AppColors.goldLight : AppColors.textMuted),
              ),
              Text(dateFmt.format(item.time), style: AppText.caption),
            ],
          ),
          IconButton(
            tooltip: 'حذف',
            visualDensity: VisualDensity.compact,
            onPressed: onDelete,
            icon: Icon(Icons.delete_outline_rounded, color: AppColors.danger),
          ),
        ],
      ),
    );
  }
}

class _TypeTag extends StatelessWidget {
  final String text;
  const _TypeTag(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      decoration: BoxDecoration(
        color: AppColors.goldWashSoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.goldBorder),
      ),
      child: Text(
        text,
        maxLines: 1,
        style: AppText.label.copyWith(
            fontSize: 11.5, color: AppColors.goldLight, height: 1.5),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
//  الحالة الفارغة
// ─────────────────────────────────────────────────────────────

class _EmptySchedule extends StatelessWidget {
  const _EmptySchedule({super.key});

  @override
  Widget build(BuildContext context) {
    return const EmptyState(
      illustration: _EmptyIllustration(),
      title: 'جدولك فارغ حتى الآن',
      message: 'هنا ستجد كل مكالمة ورسالة وهمية تجدولها، مرتّبة من الأحدث '
          'إلى الأقدم. ابدأ بأولى من تبويب «مكالمة وهمية» أو «رسالة وهمية».',
    );
  }
}

/// رسم ثابت: تقويم ذهبي + ساعة، وحولهما أيقونتا المكالمة والرسالة.
class _EmptyIllustration extends StatelessWidget {
  const _EmptyIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      height: 180,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _CalendarPainter(AppTheme.palette)),
            ),
          ),
          Positioned(
            left: 14,
            top: 22,
            child: IconBadge(
                icon: Icons.call_rounded, size: 38, color: AppColors.gold),
          ),
          Positioned(
            right: 12,
            bottom: 26,
            child: IconBadge(
                icon: Icons.sms_rounded,
                size: 38,
                color: AppColors.goldLight),
          ),
        ],
      ),
    );
  }
}

class _CalendarPainter extends CustomPainter {
  /// اللوحة الحالية: تُمرَّر حتى يُعاد الرسم عند تغيير المظهر.
  final AppPalette palette;
  const _CalendarPainter(this.palette);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    // هالة ذهبية ناعمة خلف الرسم
    final haloR = size.shortestSide * 0.62;
    canvas.drawCircle(
      Offset(cx, cy),
      haloR,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x33D4AF6A), Color(0x00D4AF6A)], // هالة ذهبية: تصلح للمظهرين
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: haloR)),
    );

    // بطاقة التقويم
    final cardRect =
        Rect.fromCenter(center: Offset(cx, cy + 6), width: 120, height: 108);
    final card = RRect.fromRectAndRadius(cardRect, const Radius.circular(20));
    canvas.drawRRect(
      card,
      Paint()..shader = AppGradients.card.createShader(cardRect),
    );

    // شريط الرأس
    canvas.save();
    canvas.clipRRect(card);
    canvas.drawRect(
      Rect.fromLTRB(
          cardRect.left, cardRect.top, cardRect.right, cardRect.top + 30),
      Paint()..color = AppColors.goldWash,
    );
    canvas.restore();

    canvas.drawRRect(
      card,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = AppColors.goldBorder,
    );

    // حلقتا التعليق
    final ringPaint = Paint()
      ..shader = AppGradients.gold
          .createShader(Rect.fromLTWH(cx - 40, cardRect.top - 10, 80, 20));
    for (final dx in const [-28.0, 28.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset(cx + dx, cardRect.top), width: 8, height: 22),
          const Radius.circular(4),
        ),
        ringPaint,
      );
    }

    // شبكة الأيام (3 × 2) مع يوم مميّز
    final dot = Paint()..color = AppColors.hairlineStrong;
    final hot = Paint()..color = AppColors.gold;
    const cols = 3;
    const rows = 2;
    final gridTop = cardRect.top + 52;
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final p = Offset(
          cardRect.left + 26 + c * ((cardRect.width - 52) / (cols - 1)),
          gridTop + r * 26,
        );
        final highlighted = r == 1 && c == 1;
        canvas.drawCircle(p, highlighted ? 6.5 : 4.5, highlighted ? hot : dot);
      }
    }

    // شارة الساعة (أسفل الطرف)
    final cc = Offset(cardRect.right - 6, cardRect.bottom - 2);
    canvas.drawCircle(cc, 25, Paint()..color = AppColors.surface3);
    canvas.drawCircle(
      cc,
      25,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.gold,
    );
    final hand = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = AppColors.goldLight;
    canvas.drawLine(cc, cc + const Offset(0, -12), hand);
    canvas.drawLine(cc, cc + const Offset(8, 4), hand);

    // لمعات صغيرة
    final spark = Paint()..color = const Color(0x66D4AF6A);
    canvas.drawCircle(Offset(cx - 78, cy + 36), 3, spark);
    canvas.drawCircle(Offset(cx + 82, cy - 40), 2.5, spark);
    canvas.drawCircle(Offset(cx + 56, cy - 70), 2, spark);
  }

  @override
  bool shouldRepaint(covariant _CalendarPainter oldDelegate) =>
      oldDelegate.palette != palette;
}
