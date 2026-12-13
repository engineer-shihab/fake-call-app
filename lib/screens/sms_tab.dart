import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../models.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../templates.dart';
import '../theme.dart';
import 'sms_default_flow.dart';

class SmsTab extends StatefulWidget {
  final VoidCallback onScheduled;
  const SmsTab({super.key, required this.onScheduled});

  @override
  State<SmsTab> createState() => _SmsTabState();
}

class _SmsTabState extends State<SmsTab> with AutomaticKeepAliveClientMixin {
  final _name = TextEditingController();
  final _number = TextEditingController();
  final _message = TextEditingController();

  bool _inbox = true;
  bool _vibrate = true;
  int _repeatDays = 0;
  DateTime _time = DateTime.now();

  // صوت إشعار الرسالة (يُحفظ بين الجلسات)
  String _sound = '';
  String _soundTitle = '';
  static const _kSound = 'sms_sound_value';
  static const _kSoundTitle = 'sms_sound_title';

  // يحفظ قيم النموذج عند التنقل بين التبويبات (ولا يعيد تشغيل حركة الدخول).
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadSound();
  }

  Future<void> _loadSound() async {
    final st = StorageService.instance;
    final v = await st.getString(_kSound);
    final t = await st.getString(_kSoundTitle);
    if (!mounted) return;
    setState(() {
      _sound = v;
      _soundTitle = t;
    });
  }

  Future<void> _setSound(String value, String title) async {
    final st = StorageService.instance;
    await st.setString(_kSound, value);
    await st.setString(_kSoundTitle, title);
    if (mounted) {
      setState(() {
        _sound = value;
        _soundTitle = title;
      });
    }
  }

  Future<void> _chooseSound() async {
    final choice = await showAppSheet<String>(
      context: context,
      title: 'صوت الرسالة',
      options: const [
        AppSheetOption<String>(
          icon: Icons.notifications_active_rounded,
          label: 'أصوات الإشعارات في النظام',
          value: 'system',
        ),
        AppSheetOption<String>(
          icon: Icons.folder_open_rounded,
          label: 'ملف صوتي من الجهاز',
          value: 'file',
        ),
        AppSheetOption<String>(
          icon: Icons.restore_rounded,
          label: 'الافتراضي',
          value: 'default',
        ),
      ],
    );
    if (choice == null) return;
    try {
      if (choice == 'default') {
        await _setSound('', '');
      } else if (choice == 'system') {
        final r = await NotificationService.instance
            .pickNotificationSound(_sound);
        if (r != null) await _setSound(r.value, r.title);
      } else {
        final r = await NotificationService.instance.pickAudioFile('sms');
        if (r != null) await _setSound(r.value, r.title);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تعذّر اختيار الصوت')));
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _time,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_time),
    );
    if (t == null) return;
    setState(() => _time = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> _pickContact() async {
    try {
      final c = await NotificationService.instance.pickContact();
      if (c == null || !mounted) return;
      setState(() {
        _name.text = c.name;
        _number.text = c.number;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تعذّر فتح جهات الاتصال')));
      }
    }
  }

  Future<void> _pickRepeat() async {
    final v = await showOptionSheet<String>(
      context: context,
      title: 'التكرار',
      options: kRepeatOptions.keys.toList(),
      selected: repeatLabel(_repeatDays),
    );
    if (v != null && mounted) {
      setState(() => _repeatDays = kRepeatOptions[v] ?? 0);
    }
  }

  Future<String?> _askNotDefault() {
    final body = _inbox
        ? 'هذا التطبيق ليس تطبيق الرسائل الافتراضي، لذلك لن تُدخل الرسالة في صندوق رسائل هاتفك، وسيظهر إشعار فقط.\n\nلإدخالها فعلياً في صندوق الوارد اجعل التطبيق هو الافتراضي (مع تحذير بالآثار الجانبية).'
        : 'الرسائل المرسلة لا تظهر في صندوق الهاتف إلا بالإدخال الحقيقي، والتطبيق ليس الافتراضي الآن.\n\nإن اخترت «جدولة فقط» تُحفظ الرسالة وتُدخل تلقائياً بتاريخها المحدد عندما تجعل التطبيق افتراضياً.';
    return showAppDialog<String>(
      context: context,
      icon: Icons.sms_rounded,
      title: 'إدخال الرسالة في صندوق الهاتف',
      message: body,
      actions: [
        const AppDialogAction(
          label: 'إلغاء',
          kind: AppDialogActionKind.quiet,
        ),
        AppDialogAction(
          label: _inbox ? 'إشعار فقط' : 'جدولة فقط',
          kind: AppDialogActionKind.secondary,
          value: 'continue',
        ),
        const AppDialogAction(
          label: 'اجعله افتراضياً',
          kind: AppDialogActionKind.primary,
          value: 'default',
        ),
      ],
    );
  }

  Future<void> _send() async {
    if (_number.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('أدخل رقم المرسل')));
      return;
    }
    if (_message.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('أدخل نص الرسالة')));
      return;
    }

    smsFlowBusy = true;
    try {
      final svc = NotificationService.instance;
      Map<String, dynamic> st = {};
      try {
        st = await svc.status();
      } catch (_) {}
      if (!mounted) return;

      if (st['smsDefault'] != true) {
        final choice = await _askNotDefault();
        if (choice == null || !mounted) return;
        if (choice == 'default') {
          final ok = await requestDefaultSmsWithWarning(context);
          if (!mounted) return;
          if (!ok) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('لم يصبح التطبيق افتراضياً، لذلك لم تُجدوَل الرسالة')));
            return;
          }
        }
      }

      final sender =
          _name.text.trim().isEmpty ? _number.text.trim() : _name.text.trim();
      final id = DateTime.now().millisecondsSinceEpoch ~/ 1000;

      await StorageService.instance.addItem(ScheduledItem(
        id: id,
        type: ItemType.sms,
        name: sender,
        number: _number.text.trim(),
        message: _message.text.trim(),
        inbox: _inbox,
        time: _time,
        vibrate: _vibrate,
        repeatDays: _repeatDays,
        ringtone: _sound,
      ));

      await svc.schedule(
        id: id,
        title: sender,
        body: _message.text.trim(),
        when: _time,
        call: false,
        vibrate: _vibrate,
        number: _number.text.trim(),
        inbox: _inbox,
        repeatDays: _repeatDays,
        ringtone: _sound,
      );
      widget.onScheduled();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('تمت الجدولة')));
      }
    } finally {
      smsFlowBusy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // مطلوب لـ AutomaticKeepAliveClientMixin
    final timeText = DateFormat('yyyy/M/d   hh:mm a', 'ar').format(_time);

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── القوالب المحفوظة ──
          FadeSlideIn(
            index: 0,
            child: TemplatesBar(
              kind: 'sms',
              suggestTitle: () => _name.text.trim().isNotEmpty
                  ? _name.text.trim()
                  : _number.text.trim(),
              hasContent: () =>
                  _name.text.trim().isNotEmpty || _number.text.trim().isNotEmpty,
              current: (title) => FakeTemplate(
                title: title,
                name: _name.text.trim(),
                number: _number.text.trim(),
                message: _message.text.trim(),
              ),
              onApply: (t) {
                if (!mounted) return;
                setState(() {
                  _name.text = t.name;
                  _number.text = t.number;
                  _message.text = t.message;
                });
              },
            ),
          ),

          // ── المرسل والرقم والنص ──
          FadeSlideIn(
            index: 0,
            child: Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  FieldRow(
                    controller: _name,
                    icon: Icons.person_rounded,
                    hint: 'اسم المرسل',
                    trailing: HeaderIconButton(
                      icon: Icons.contacts_rounded,
                      tooltip: 'اختيار من جهات الاتصال',
                      onPressed: _pickContact,
                    ),
                  ),
                  const Divider(height: 1),
                  FieldRow(
                    controller: _number,
                    icon: Icons.phone_rounded,
                    hint: 'رقم المرسل',
                    ltr: true,
                    keyboardType: TextInputType.phone,
                    style: AppText.numeric,
                  ),
                  const Divider(height: 1),
                  FieldRow(
                    controller: _message,
                    icon: Icons.chat_bubble_outline_rounded,
                    hint: 'نص الرسالة',
                    minLines: 4,
                    maxLines: 6,
                  ),
                ],
              ),
            ),
          ),

          // ── وارد / مرسلة ──
          FadeSlideIn(
            index: 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader('تظهر الرسالة في'),
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: SegmentedTwo(
                    firstLabel: 'صندوق الوارد',
                    secondLabel: 'المرسلة',
                    firstIcon: Icons.inbox_rounded,
                    secondIcon: Icons.outbox_rounded,
                    firstSelected: _inbox,
                    onChanged: (v) => setState(() => _inbox = v),
                  ),
                ),
              ],
            ),
          ),

          // ── الوقت ──
          FadeSlideIn(
            index: 2,
            child: Panel(
              onTap: _pickTime,
              child: SelectionRow(
                icon: Icons.event_rounded,
                title: 'وقت الرسالة',
                value: timeText,
              ),
            ),
          ),

          // ── التكرار ──
          FadeSlideIn(
            index: 2,
            child: Panel(
              onTap: _pickRepeat,
              child: SelectionRow(
                icon: Icons.repeat_rounded,
                title: 'التكرار',
                value: repeatLabel(_repeatDays),
              ),
            ),
          ),

          // ── صوت الرسالة + الاهتزاز ──
          FadeSlideIn(
            index: 3,
            child: Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  TapRow(
                    onTap: _chooseSound,
                    child: SelectionRow(
                      icon: Icons.music_note_rounded,
                      title: 'صوت الرسالة',
                      value: _soundTitle.isEmpty
                          ? 'نغمة النظام الافتراضية'
                          : _soundTitle,
                    ),
                  ),
                  const Divider(height: 1, indent: 72, endIndent: 16),
                  SwitchRow(
                    icon: Icons.vibration_rounded,
                    title: 'اهتزاز',
                    value: _vibrate,
                    onChanged: (v) => setState(() => _vibrate = v),
                  ),
                ],
              ),
            ),
          ),

          FadeSlideIn(
            index: 4,
            child: SendButton(onPressed: _send, icon: Icons.send_rounded),
          ),
        ],
      ),
    );
  }
}
