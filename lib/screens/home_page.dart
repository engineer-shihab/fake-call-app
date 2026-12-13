import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../theme.dart';
import 'call_tab.dart';
import 'schedule_tab.dart';
import 'settings_screen.dart';
import 'sms_default_flow.dart';
import 'sms_tab.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final TabController _tabs;
  final GlobalKey<ScheduleTabState> _scheduleKey = GlobalKey();
  bool _asking = false;
  bool _restoreAsked = false; // مرة واحدة لكل جلسة

  @override
  void initState() {
    super.initState();
    // في واجهة RTL أول تبويب يظهر على اليمين، لذلك الترتيب:
    // 0 = الجدول الزمني (يمين) ، 1 = رسالة وهمية ، 2 = مكالمة وهمية (يسار)
    _tabs = TabController(length: 3, vsync: this, initialIndex: 2);
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) setState(() {});
      if (_tabs.index == 0) _scheduleKey.currentState?.reload();
    });
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeOfferRestore());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Future.delayed(const Duration(milliseconds: 600), _maybeOfferRestore);
    }
  }

  /// إن كان التطبيق هو الافتراضي ولا توجد رسائل مجدولة أو معلّقة: نعرض استعادة التطبيق السابق.
  Future<void> _maybeOfferRestore() async {
    if (!mounted || _asking || smsFlowBusy) return;
    try {
      final st = await NotificationService.instance.status();
      final isDef = st['smsDefault'] == true;
      final future = (st['smsFuture'] as int?) ?? 0;
      final pending = (st['smsPending'] as int?) ?? 0;
      if (!isDef || future > 0 || pending > 0) {
        if (!isDef || future > 0) _restoreAsked = false;
        return;
      }
      if (_restoreAsked || smsFlowBusy || !mounted) return;
      _asking = true;
      _restoreAsked = true;
      await showRestoreSmsDialog(context, st);
    } catch (_) {
    } finally {
      _asking = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _clearSchedule() async {
    final ok = await showAppDialog<bool>(
      context: context,
      icon: Icons.delete_outline_rounded,
      tone: AppDialogTone.danger,
      title: 'حذف الجدول',
      message: 'حذف كل العناصر المجدولة؟',
      messageAlign: TextAlign.center,
      actions: const [
        AppDialogAction(
          label: 'إلغاء',
          kind: AppDialogActionKind.secondary,
          value: false,
        ),
        AppDialogAction(
          label: 'حذف',
          kind: AppDialogActionKind.destructive,
          value: true,
        ),
      ],
    );
    if (ok == true) {
      await StorageService.instance.clearItems();
      await NotificationService.instance.cancelAll();
      _scheduleKey.currentState?.reload();
    }
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final onSchedule = _tabs.index == 0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: kSystemOverlay,
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: AppGradients.backdrop),
          child: SafeArea(
            child: Column(
              children: [
                FadeSlideIn(
                  index: 0,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpacing.xl, 14, AppSpacing.xl, 0),
                    child: _Header(
                      onSchedule: onSchedule,
                      onAction: onSchedule ? _clearSchedule : _openSettings,
                    ),
                  ),
                ),
                FadeSlideIn(
                  index: 1,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpacing.xl, 18, AppSpacing.xl, AppSpacing.md),
                    child: PillTabBar(
                      controller: _tabs,
                      tabs: const [
                        PillTabData(Icons.event_note_rounded, 'الجدول الزمني'),
                        PillTabData(Icons.sms_rounded, 'رسالة وهمية'),
                        PillTabData(Icons.call_rounded, 'مكالمة وهمية'),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabs,
                    children: [
                      ScheduleTab(key: _scheduleKey),
                      SmsTab(
                          onScheduled: () =>
                              _scheduleKey.currentState?.reload()),
                      CallTab(
                          onScheduled: () =>
                              _scheduleKey.currentState?.reload()),
                    ],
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

class _Header extends StatelessWidget {
  final bool onSchedule;
  final VoidCallback onAction;

  const _Header({required this.onSchedule, required this.onAction});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const BrandMark(size: 50),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(kAppTitle, style: AppText.display),
              Text(kAppTagline, style: AppText.caption),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        AnimatedSwitcher(
          duration: AppMotion.normal,
          switchInCurve: AppMotion.curve,
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.85, end: 1.0).animate(anim),
              child: child,
            ),
          ),
          child: HeaderIconButton(
            key: ValueKey<bool>(onSchedule),
            icon: onSchedule
                ? Icons.delete_outline_rounded
                : Icons.settings_rounded,
            tooltip: onSchedule ? 'حذف كل المجدول' : 'الإعدادات',
            danger: onSchedule,
            onPressed: onAction,
          ),
        ),
      ],
    );
  }
}
