import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../models.dart';
import '../services/trash_service.dart';
import '../theme.dart';

/// سلة المحذوفات: استرجاع، حذف نهائي، أو إفراغ السلة.
class TrashScreen extends StatefulWidget {
  const TrashScreen({super.key});

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
  List<TrashEntry> _entries = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await TrashService.load();
    if (mounted) {
      setState(() {
        _entries = l;
        _loaded = true;
      });
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _restore(TrashEntry e) async {
    final scheduled = await TrashService.restore(e.item.id);
    await _load();
    _toast(scheduled
        ? 'تم استرجاع العنصر وإعادة جدولته'
        : 'تم استرجاع العنصر (وقته مضى فلم تُعد جدولته)');
  }

  Future<void> _deleteForever(TrashEntry e) async {
    final ok = await showAppDialog<bool>(
      context: context,
      icon: Icons.delete_forever_rounded,
      tone: AppDialogTone.danger,
      title: 'حذف نهائي',
      message: 'سيُحذف «${e.item.name}» نهائياً ولا يمكن استرجاعه.',
      actions: [
        const AppDialogAction(
            label: 'إلغاء', kind: AppDialogActionKind.quiet),
        const AppDialogAction(
          label: 'حذف نهائي',
          kind: AppDialogActionKind.destructive,
          value: true,
        ),
      ],
    );
    if (ok != true) return;
    await TrashService.deleteForever(e.item.id);
    await _load();
  }

  Future<void> _emptyAll() async {
    final ok = await showAppDialog<bool>(
      context: context,
      icon: Icons.delete_sweep_rounded,
      tone: AppDialogTone.danger,
      title: 'إفراغ السلة',
      message: 'سيُحذف كل ما في السلة (${_entries.length}) نهائياً.',
      actions: [
        const AppDialogAction(
            label: 'إلغاء', kind: AppDialogActionKind.quiet),
        const AppDialogAction(
          label: 'إفراغ السلة',
          kind: AppDialogActionKind.destructive,
          value: true,
        ),
      ],
    );
    if (ok != true) return;
    await TrashService.empty();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('yyyy/M/d  hh:mm a', 'ar');
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: kSystemOverlay,
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: AppGradients.backdrop),
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl, 14, AppSpacing.xl, AppSpacing.md),
                  child: Row(
                    children: [
                      HeaderIconButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'رجوع',
                        onPressed: () => Navigator.maybePop(context),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('سلة المحذوفات', style: AppText.display),
                            Text(
                                'تُمسح العناصر تلقائياً بعد ${TrashService.keepDays} يوماً',
                                style: AppText.caption),
                          ],
                        ),
                      ),
                      if (_entries.isNotEmpty)
                        HeaderIconButton(
                          icon: Icons.delete_sweep_rounded,
                          tooltip: 'إفراغ السلة',
                          danger: true,
                          onPressed: _emptyAll,
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: !_loaded
                      ? const SizedBox.shrink()
                      : _entries.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.huge),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconBadge(
                                        icon: Icons.delete_outline_rounded,
                                        size: 64,
                                        color: AppColors.goldLight),
                                    const SizedBox(height: AppSpacing.xl),
                                    Text('السلة فارغة', style: AppText.title),
                                    const SizedBox(height: AppSpacing.sm),
                                    Text(
                                      'العناصر التي تحذفها من الجدول الزمني تظهر هنا ويمكنك استرجاعها.',
                                      textAlign: TextAlign.center,
                                      style: AppText.body.copyWith(
                                          color: AppColors.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.xl,
                                  AppSpacing.sm,
                                  AppSpacing.xl,
                                  AppSpacing.xxl),
                              itemCount: _entries.length,
                              itemBuilder: (_, i) =>
                                  _row(_entries[i], dateFmt),
                            ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(TrashEntry e, DateFormat fmt) {
    final it = e.item;
    final isCall = it.type == ItemType.call;
    return Panel(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      child: Row(
        children: [
          IconBadge(
            icon: isCall ? Icons.call_rounded : Icons.sms_rounded,
            size: 44,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(it.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.bodyStrong),
                Text(
                  isCall ? it.number : it.message,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: isCall ? TextDirection.ltr : null,
                  style: AppText.caption,
                ),
                Text('موعده: ${fmt.format(it.time)}', style: AppText.caption),
              ],
            ),
          ),
          IconButton(
            tooltip: 'استرجاع',
            visualDensity: VisualDensity.compact,
            onPressed: () => _restore(e),
            icon: Icon(Icons.restore_rounded, color: AppColors.gold),
          ),
          IconButton(
            tooltip: 'حذف نهائي',
            visualDensity: VisualDensity.compact,
            onPressed: () => _deleteForever(e),
            icon: Icon(Icons.delete_forever_rounded, color: AppColors.danger),
          ),
        ],
      ),
    );
  }
}
