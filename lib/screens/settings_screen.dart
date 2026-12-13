import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../quick_call.dart';
import '../services/notification_service.dart';
import '../security/app_lock_settings.dart';
import '../services/storage_service.dart';
import '../templates.dart';
import '../theme.dart';
import 'about_developer_screen.dart';
import 'privacy_screen.dart';
import 'sms_default_flow.dart';

const String kAppVersion = '1.1.8.1';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  bool _callLog = false;
  Map<String, dynamic> _st = {};
  String _quickSrc = 'آخر مكالمة أرسلتها';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    StorageService.instance.getCallLogEnabled().then((v) {
      if (mounted) setState(() => _callLog = v);
    });
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // عند الرجوع من شاشة إعدادات النظام نحدّث حالة الأذونات
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    try {
      final s = await NotificationService.instance.status();
      final src = await QuickCallPrefs.describeSource();
      if (mounted) {
        setState(() {
          _st = s;
          _quickSrc = src;
        });
      }
    } catch (_) {}
  }

  bool _ok(String k) => _st[k] == true;
  int get _sdk => (_st['sdk'] as int?) ?? 0;

  String get _smsSubtitle {
    if (!_ok('smsDefault')) {
      return 'غير مفعّل: الرسائل تظهر كإشعار فقط. اضغط لتفعيل الإدخال في صندوق الهاتف';
    }
    final prev = (_st['smsPrevLabel'] as String?) ?? '';
    return prev.isEmpty
        ? 'التطبيق هو الافتراضي الآن. اضغط لاستعادة تطبيقك السابق'
        : 'التطبيق هو الافتراضي الآن. اضغط لاستعادة تطبيقك السابق ($prev)';
  }

  void _callLogDenied() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: const Text('لم يُمنح إذن سجل المكالمات، لذلك لا يمكن إدراج السجلات'),
      action: SnackBarAction(
        label: 'فتح الإعدادات',
        onPressed: () => NotificationService.instance.openSettings('app'),
      ),
    ));
  }

  Future<void> _toggleCallLog(bool v) async {
    if (v) {
      bool ok = false;
      try {
        ok = await NotificationService.instance.requestCallLogPermission();
      } catch (_) {}
      if (!ok) {
        _callLogDenied();
        setState(() => _callLog = false);
        await StorageService.instance.setCallLogEnabled(false);
        await NotificationService.instance.setCallLogEnabled(false);
        _refresh();
        return;
      }
    }
    setState(() => _callLog = v);
    await StorageService.instance.setCallLogEnabled(v);
    await NotificationService.instance.setCallLogEnabled(v);
    _refresh();
  }

  Future<void> _smsTap() async {
    if (_ok('smsDefault')) {
      await showRestoreSmsDialog(context, _st);
    } else {
      await requestDefaultSmsWithWarning(context);
    }
    _refresh();
  }

  // ───────── التشغيل السريع ─────────

  int get _quickDelay => (_st['quickDelay'] as int?) ?? 10;
  int get _shakeSens => (_st['shakeSens'] as int?) ?? 2;

  String _sensLabel(int v) => v == 1
      ? 'منخفضة (هزّ قوي)'
      : v == 3
          ? 'عالية (هزّ خفيف)'
          : 'متوسطة';

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickQuickSource() async {
    final list = await TemplateStore.load('call');
    if (!mounted) return;
    final choice = await showAppSheet<String>(
      context: context,
      title: 'بيانات المكالمة السريعة',
      options: [
        const AppSheetOption<String>(
          icon: Icons.history_rounded,
          label: 'آخر مكالمة أرسلتها',
          subtitle: 'تتحدّث تلقائياً مع كل مكالمة واردة تُرسلها',
          value: 'last',
        ),
        for (int i = 0; i < list.length; i++)
          AppSheetOption<String>(
            icon: Icons.bookmark_rounded,
            label: list[i].title,
            subtitle: list[i].number,
            value: 'tpl:$i',
          ),
      ],
    );
    if (choice == null) return;
    if (choice == 'last') {
      await QuickCallPrefs.setSource();
    } else {
      final i = int.tryParse(choice.substring(4)) ?? -1;
      if (i >= 0 && i < list.length) {
        await QuickCallPrefs.setSource(templateTitle: list[i].title);
      }
    }
    _refresh();
  }

  Future<void> _pickQuickDelay() async {
    final v = await showOptionSheet<int>(
      context: context,
      title: 'التأخير قبل الرنين',
      options: QuickCallPrefs.delays.values.toList(),
      selected: _quickDelay,
      labelOf: QuickCallPrefs.delayLabel,
    );
    if (v == null) return;
    await NotificationService.instance.setQuickOptions(delay: v);
    _refresh();
  }

  Future<void> _quickTest() async {
    try {
      final d = await NotificationService.instance.quickTrigger();
      if (d < 0) {
        _toast('لم تبدأ: هناك مكالمة جارية أو ضغطت مرتين بسرعة');
      } else {
        _toast('ستصلك المكالمة بعد ${QuickCallPrefs.delayLabel(d)}');
      }
    } catch (_) {
      _toast('تعذّر بدء المكالمة السريعة');
    }
  }

  Future<void> _toggleShake(bool v) async {
    if (v) {
      final ok = await showAppDialog<bool>(
        context: context,
        icon: Icons.vibration_rounded,
        tone: AppDialogTone.warning,
        title: 'تفعيل الهز السريع',
        content: const AppBulletList(
          intro: 'اقرأ هذا قبل التفعيل:',
          items: [
            'يعمل عبر خدمة دائمة في الخلفية، ويفرض أندرويد لها إشعاراً صغيراً صامتاً في الشريط العلوي لا يمكن إخفاؤه.',
            'يقرأ مستشعر الحركة فقط والشاشة مضاءة، فاستهلاك البطارية صغير. أما والشاشة مطفأة فلا يعمل، إلا إن فعّلت الخيار الإضافي (وهو أغلى بكثير في البطارية).',
            'قد يوقف نظام سامسونج الخدمة أحياناً. أضف التطبيق إلى "تطبيقات لا تنام أبداً" من إعدادات البطارية.',
            'بعد "إيقاف إجباري" للتطبيق لا يعمل الهز حتى تفتح التطبيق مرة أخرى.',
            'قد يحدث هزّ بالخطأ أثناء المشي أو الركض. خفّض الحساسية إن لزم.',
            'لا يستخدم الإنترنت ولا يرسل أي بيانات.',
          ],
        ),
        actions: const [
          AppDialogAction(
            label: 'تفعيل',
            kind: AppDialogActionKind.primary,
            value: true,
          ),
          AppDialogAction(
            label: 'إلغاء',
            kind: AppDialogActionKind.secondary,
            value: false,
          ),
        ],
      );
      if (ok != true) return;
    }
    try {
      await NotificationService.instance.setShake(v);
    } catch (_) {
      _toast('تعذّر تشغيل خدمة الهز');
    }
    _refresh();
  }

  Future<void> _pickShakeSens() async {
    final v = await showOptionSheet<int>(
      context: context,
      title: 'حساسية الهز',
      options: const [3, 2, 1],
      selected: _shakeSens,
      labelOf: _sensLabel,
    );
    if (v == null) return;
    await NotificationService.instance.setQuickOptions(shakeSens: v);
    _refresh();
  }

  /// تقرير مشكلة: يجمع معلومات الجهاز (بلا أي بيانات شخصية) ويفتح نافذة المشاركة.
  Future<void> _reportProblem() async {
    String yn(String k) => _ok(k) ? 'مفعّل' : 'غير مفعّل';
    final model = (_st['model'] as String? ?? '').trim();
    final maker = (_st['manufacturer'] as String? ?? '').trim();
    final text = [
      'تقرير مشكلة - $kAppTitle',
      '',
      'اكتب وصف المشكلة وما كنت تفعله قبل حدوثها:',
      '',
      '',
      '──────── معلومات الجهاز ────────',
      'النسخة: $kAppVersion',
      'الجهاز: $maker $model',
      'أندرويد: ${_st['release'] ?? '-'} (API $_sdk)',
      'المظهر: ${ThemeController.labelOf(ThemeController.mode.value)}',
      'الإشعارات: ${yn('notifications')}',
      'الإشعارات بملء الشاشة: ${yn('fullScreen')}',
      'العرض فوق التطبيقات: ${yn('overlay')}',
      'تجاهل تحسين البطارية: ${yn('battery')}',
      'المنبّهات الدقيقة: ${yn('exactAlarm')}',
      'وضع المنبّه: ${yn('clockMode')}',
      'تطبيق الرسائل الافتراضي: ${yn('smsDefault')}',
      'إذن سجل المكالمات: ${yn('callLogPerm')}',
      'الهز لبدء مكالمة: ${yn('shake')}',
    ].join('\n');
    try {
      await NotificationService.instance.shareText(
        title: 'إرسال تقرير المشكلة',
        subject: 'تقرير مشكلة - $kAppTitle $kAppVersion',
        text: text,
      );
    } catch (_) {
      if (!mounted) return;
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر فتح المشاركة، نُسخ التقرير للحافظة')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sampleDate = DateFormat('yyyy/M/d', 'ar').format(DateTime.now());
    final samsung =
        (_st['manufacturer'] as String? ?? '').toLowerCase() == 'samsung';
    final loaded = _st.isNotEmpty;
    const divider = Divider(height: 1, indent: 72, endIndent: 16);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: kSystemOverlay,
      child: Scaffold(
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: AppGradients.backdrop),
          child: SafeArea(
            child: Column(
              children: [
                const FadeSlideIn(
                  index: 0,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                        AppSpacing.xl, 14, AppSpacing.xl, AppSpacing.md),
                    child: _SettingsHeader(),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.xl,
                        AppSpacing.sm, AppSpacing.xl, AppSpacing.huge),
                    children: [
                      // ── القفل والخصوصية ──
                      const FadeSlideIn(
                        key: ValueKey<String>('sec-lock'),
                        index: 1,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SectionHeader('الأمان'),
                            AppLockSettingsTile(),
                          ],
                        ),
                      ),

                      // ── المظهر (داكن / فاتح / حسب النظام) ──
                      FadeSlideIn(
                        key: const ValueKey<String>('sec-theme'),
                        index: 1,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SectionHeader('المظهر'),
                            Panel(
                              padding: EdgeInsets.zero,
                              child: SettingRow(
                                icon: Icons.palette_rounded,
                                title: 'مظهر التطبيق',
                                subtitle: ThemeController.labelOf(
                                    ThemeController.mode.value),
                                onTap: _pickTheme,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // ── أذونات المكالمة الحقيقية والجدولة ──
                      if (loaded)
                        FadeSlideIn(
                          key: const ValueKey<String>('sec-perm'),
                          index: 1,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SectionHeader('الأذونات والجدولة الموثوقة'),
                              Panel(
                                padding: EdgeInsets.zero,
                                child: Column(
                                  children: [
                                    _perm(
                                      Icons.notifications_active_rounded,
                                      'الإشعارات',
                                      'مطلوب لظهور المكالمة والرسالة',
                                      _ok('notifications'),
                                      () async {
                                        await NotificationService.instance
                                            .init();
                                        await NotificationService.instance
                                            .openSettings('notifications');
                                      },
                                    ),
                                    if (_sdk >= 34) ...[
                                      divider,
                                      _perm(
                                        Icons.fullscreen_rounded,
                                        'الإشعارات بملء الشاشة',
                                        'لظهور المكالمة فوق شاشة القفل',
                                        _ok('fullScreen'),
                                        () => NotificationService.instance
                                            .openSettings('fullScreen'),
                                      ),
                                    ],
                                    divider,
                                    _perm(
                                      Icons.layers_rounded,
                                      'العرض فوق التطبيقات الأخرى',
                                      'اختياري: لظهور شاشة المكالمة كاملة والهاتف مفتوح',
                                      _ok('overlay'),
                                      () => NotificationService.instance
                                          .openSettings('overlay'),
                                    ),
                                    divider,
                                    _perm(
                                      Icons.battery_charging_full_rounded,
                                      'تجاهل تحسين البطارية',
                                      samsung
                                          ? 'يُنصح بتفعيله. وفي سامسونج أضف التطبيق أيضاً إلى "تطبيقات لا تنام أبداً" من إعدادات البطارية'
                                          : 'يُنصح بتفعيله لضمان الدقة والتطبيق مغلق',
                                      _ok('battery'),
                                      () => NotificationService.instance
                                          .openSettings('battery'),
                                    ),
                                    if (_sdk >= 31 && !_ok('exactAlarm')) ...[
                                      divider,
                                      _perm(
                                        Icons.alarm_rounded,
                                        'المنبّهات الدقيقة',
                                        'غير ممنوح: سيُستخدم وضع المنبّه تلقائياً',
                                        false,
                                        () => NotificationService.instance
                                            .openSettings('exactAlarm'),
                                      ),
                                    ],
                                    divider,
                                    SettingSwitchRow(
                                      icon: Icons.alarm_on_rounded,
                                      title: 'وضع المنبّه (الأدق)',
                                      subtitle:
                                          'أضمن توقيتاً أثناء توفير الطاقة، لكنه يُظهر رمز منبّه في شريط الحالة حتى موعد المكالمة',
                                      value: _ok('clockMode'),
                                      onChanged: (v) async {
                                        await NotificationService.instance
                                            .setClockMode(v);
                                        _refresh();
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                      // ── الرسائل الوهمية في صندوق الهاتف ──
                      if (loaded)
                        FadeSlideIn(
                          key: const ValueKey<String>('sec-sms'),
                          index: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SectionHeader(
                                  'الرسائل الوهمية في صندوق الهاتف'),
                              Panel(
                                padding: EdgeInsets.zero,
                                child: Column(
                                  children: [
                                    _perm(
                                      Icons.sms_rounded,
                                      'تطبيق الرسائل الافتراضي',
                                      _smsSubtitle,
                                      _ok('smsDefault'),
                                      _smsTap,
                                    ),
                                    if (((_st['smsPending'] as int?) ?? 0) >
                                        0) ...[
                                      divider,
                                      SettingRow(
                                        icon: Icons.hourglass_bottom_rounded,
                                        title: 'رسائل بانتظار الإدخال',
                                        subtitle:
                                            '${_st['smsPending']} رسالة تُدخل تلقائياً عندما يصبح التطبيق افتراضياً',
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                      // ── التشغيل السريع ──
                      if (loaded)
                        FadeSlideIn(
                          key: const ValueKey<String>('sec-quick'),
                          index: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SectionHeader('التشغيل السريع'),
                              Panel(
                                padding: EdgeInsets.zero,
                                child: Column(
                                  children: [
                                    const SettingRow(
                                      icon: Icons.touch_app_rounded,
                                      title: 'الاختصارات والويدجت',
                                      subtitle:
                                          'اضغط مطوّلاً على أيقونة التطبيق في الشاشة الرئيسية لاختيار "مكالمة سريعة". ولإضافة الويدجت: اضغط مطوّلاً على مساحة فارغة ← الأدوات ← "مكالمة سريعة"',
                                    ),
                                    divider,
                                    SettingRow(
                                      icon: Icons.bookmark_rounded,
                                      title: 'بيانات المكالمة السريعة',
                                      subtitle: _quickSrc,
                                      onTap: _pickQuickSource,
                                    ),
                                    divider,
                                    SettingRow(
                                      icon: Icons.timer_rounded,
                                      title: 'التأخير قبل الرنين',
                                      subtitle:
                                          QuickCallPrefs.delayLabel(_quickDelay),
                                      onTap: _pickQuickDelay,
                                    ),
                                    divider,
                                    SettingRow(
                                      icon: Icons.play_circle_outline_rounded,
                                      title: 'جرّب الآن',
                                      subtitle:
                                          'يبدأ مكالمة وهمية بالإعدادات أعلاه',
                                      onTap: _quickTest,
                                    ),
                                    divider,
                                    SettingSwitchRow(
                                      icon: Icons.vibration_rounded,
                                      title: 'الهز لبدء مكالمة',
                                      subtitle: _ok('shake')
                                          ? 'مفعّل: اهزز الجوال (الشاشة مضاءة) لبدء المكالمة السريعة'
                                          : 'معطّل. يحتاج خدمة خلفية وإشعاراً دائماً، وسنشرح التكلفة قبل التفعيل',
                                      value: _ok('shake'),
                                      onChanged: _toggleShake,
                                    ),
                                    if (_ok('shake')) ...[
                                      divider,
                                      SettingRow(
                                        icon: Icons.speed_rounded,
                                        title: 'حساسية الهز',
                                        subtitle: _sensLabel(_shakeSens),
                                        onTap: _pickShakeSens,
                                      ),
                                      divider,
                                      SettingSwitchRow(
                                        icon: Icons.battery_alert_rounded,
                                        title: 'العمل والشاشة مطفأة',
                                        subtitle:
                                            'يُبقي المعالج مستيقظاً لقراءة المستشعر فيستهلك بطارية أكثر بشكل ملحوظ. فعّله فقط إن احتجته',
                                        value: _ok('shakeScreenOff'),
                                        onChanged: (v) async {
                                          await NotificationService.instance
                                              .setQuickOptions(
                                                  shakeScreenOff: v);
                                          _refresh();
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                      // ── سجل المكالمات ──
                      FadeSlideIn(
                        key: const ValueKey<String>('sec-log'),
                        index: 3,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SectionHeader('سجل المكالمات'),
                            Panel(
                              padding: EdgeInsets.zero,
                              child: Column(
                                children: [
                                  SettingSwitchRow(
                                    icon: Icons.call_rounded,
                                    title: 'أدخل سجل مكالمات',
                                    subtitle:
                                        'يُدرج المكالمة الوهمية في سجل هاتفك (يتطلب إذن سجل المكالمات)',
                                    value: _callLog,
                                    onChanged: _toggleCallLog,
                                  ),
                                  if (_callLog &&
                                      _st.isNotEmpty &&
                                      !_ok('callLogPerm')) ...[
                                    divider,
                                    SettingRow(
                                      icon: Icons.error_outline_rounded,
                                      iconColor: AppColors.warning,
                                      title: 'إذن سجل المكالمات غير ممنوح',
                                      subtitle:
                                          'لن تُدرج السجلات حتى تمنح الإذن. اضغط للمنح',
                                      onTap: () async {
                                        final ok = await NotificationService
                                            .instance
                                            .requestCallLogPermission();
                                        if (!ok) _callLogDenied();
                                        _refresh();
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // ── عن التطبيق ──
                      FadeSlideIn(
                        key: const ValueKey<String>('sec-about'),
                        index: 4,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SectionHeader('عن التطبيق'),
                            Panel(
                              padding: EdgeInsets.zero,
                              child: Column(
                                children: [
                                  SettingRow(
                                    icon: Icons.bug_report_rounded,
                                    title: 'الإبلاغ عن مشكلة',
                                    subtitle:
                                        'يرسل وصفك مع معلومات الجهاز عبر البريد أو واتساب',
                                    onTap: _reportProblem,
                                  ),
                                  divider,
                                  SettingRow(
                                    icon: Icons.settings_applications_rounded,
                                    title: 'إعدادات التطبيق في النظام',
                                    subtitle:
                                        'الأذونات، الإشعارات، التخزين، وإيقاف التطبيق',
                                    onTap: () => NotificationService.instance
                                        .openSettings('app'),
                                  ),
                                  divider,
                                  SettingRow(
                                    icon: Icons.calendar_today_rounded,
                                    title: 'تنسيق التاريخ',
                                    trailing: _ValueText(sampleDate, ltr: true),
                                  ),
                                  divider,
                                  const SettingRow(
                                    icon: Icons.language_rounded,
                                    title: 'اللغة',
                                    trailing: _ValueText('العربية'),
                                  ),
                                  divider,
                                  const SettingRow(
                                    icon: Icons.info_outline_rounded,
                                    title: 'النسخة',
                                    trailing:
                                        _ValueText(kAppVersion, ltr: true),
                                  ),
                                  divider,
                                  SettingRow(
                                    icon: Icons.code_rounded,
                                    title: 'حول المطوّر',
                                    subtitle: 'تواصل معي واقترح ما تريد',
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              const AboutDeveloperScreen()),
                                    ),
                                  ),
                                  divider,
                                  SettingRow(
                                    icon: Icons.lock_rounded,
                                    title: 'سياسة الخصوصية',
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              const PrivacyScreen()),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const FadeSlideIn(
                        key: ValueKey<String>('sec-footer'),
                        index: 5,
                        child: _AboutFooter(),
                      ),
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

  /// اختيار مظهر التطبيق. التبديل فوري ويُحفظ بين الجلسات.
  Future<void> _pickTheme() async {
    final cur = ThemeController.mode.value;
    final v = await showAppSheet<AppThemeMode>(
      context: context,
      title: 'مظهر التطبيق',
      options: [
        AppSheetOption<AppThemeMode>(
          icon: Icons.dark_mode_rounded,
          label: 'داكن',
          subtitle: 'أوبسيديان وذهب (الشكل الحالي)',
          value: AppThemeMode.dark,
          selected: cur == AppThemeMode.dark,
        ),
        AppSheetOption<AppThemeMode>(
          icon: Icons.light_mode_rounded,
          label: 'فاتح',
          subtitle: 'عاجي دافئ مع ذهب نحاسي',
          value: AppThemeMode.light,
          selected: cur == AppThemeMode.light,
        ),
        AppSheetOption<AppThemeMode>(
          icon: Icons.brightness_auto_rounded,
          label: 'حسب النظام',
          subtitle: 'يتبع الوضع الداكن/الفاتح في إعدادات هاتفك',
          value: AppThemeMode.system,
          selected: cur == AppThemeMode.system,
        ),
      ],
    );
    if (v == null || v == cur) return;
    await ThemeController.setMode(v);
    if (mounted) setState(() {});
  }

  /// صف إذن/حالة: وصف كامل متعدد الأسطر + شارة الحالة.
  Widget _perm(IconData icon, String title, String sub, bool ok,
      VoidCallback onTap) {
    return SettingRow(
      icon: icon,
      title: title,
      subtitle: sub,
      trailing: StatusBadge(
        ok: ok,
        okLabel: 'مفعّل',
        badLabel: 'غير مفعّل',
      ),
      onTap: onTap,
    );
  }
}

/// ترويسة الإعدادات: نفس لغة ترويسة الصفحة الرئيسية (زر مربع + عنوان + سطر وصف).
class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        HeaderIconButton(
          // في واجهة RTL يُقلب السهم تلقائياً فيشير لليمين (اتجاه الرجوع).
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
              Text('الإعدادات', style: AppText.display),
              Text('الأذونات والجدولة والتفضيلات', style: AppText.caption),
            ],
          ),
        ),
      ],
    );
  }
}

/// قيمة نصية في نهاية صف (التاريخ، اللغة، النسخة).
class _ValueText extends StatelessWidget {
  final String text;
  final bool ltr;

  const _ValueText(this.text, {this.ltr = false});

  @override
  Widget build(BuildContext context) {
    final t = Text(
      text,
      style: AppText.bodyStrong.copyWith(color: AppColors.goldLight),
    );
    if (!ltr) return t;
    return Directionality(textDirection: TextDirection.ltr, child: t);
  }
}

/// تذييل بشعار التطبيق واسمه.
class _AboutFooter extends StatelessWidget {
  const _AboutFooter();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: Column(
        children: [
          const BrandMark(size: 60),
          const SizedBox(height: AppSpacing.md),
          Text(kAppTitle, style: AppText.title),
          Text(kAppTagline, style: AppText.caption),
        ],
      ),
    );
  }
}
