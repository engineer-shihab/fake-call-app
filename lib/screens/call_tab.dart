import 'package:flutter/material.dart';

import '../models.dart';
import '../quick_call.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../templates.dart';
import '../theme.dart';

class CallTab extends StatefulWidget {
  final VoidCallback onScheduled;
  const CallTab({super.key, required this.onScheduled});

  @override
  State<CallTab> createState() => _CallTabState();
}

class _CallTabState extends State<CallTab>
    with AutomaticKeepAliveClientMixin {
  final _name = TextEditingController();
  final _number = TextEditingController(text: '202-456-1111');

  String _numberType = 'موبايل';
  String _delayLabel = 'الآن';
  static const _kindIn = 'واردة (ترنّ)';
  static const _kindOut = 'صادرة (سجل فقط)';
  String _kind = _kindIn;
  String _outDurLabel = 'دقيقة';
  static const Map<String, int> _outDurations = {
    '30 ثانية': 30,
    'دقيقة': 60,
    'دقيقتان': 120,
    '5 دقائق': 300,
    '10 دقائق': 600,
  };
  String _device = 'Samsung Galaxy S6';
  bool _vibrate = true;
  int _repeatDays = 0;

  // النغمة وصوت المتصل (تُحفظ بين الجلسات)
  String _ringtone = '';
  String _ringtoneTitle = '';
  String _voice = '';
  String _voiceTitle = '';

  static const _kRingtone = 'ringtone_value';
  static const _kRingtoneTitle = 'ringtone_title';
  static const _kVoice = 'voice_value';
  static const _kVoiceTitle = 'voice_title';

  static const _types = ['موبايل', 'عمل', 'منزل', 'أخرى'];
  static const Map<String, Duration> _delays = {
    'الآن': Duration.zero,
    '5 ثوانٍ': Duration(seconds: 5),
    '10 ثوانٍ': Duration(seconds: 10),
    '30 ثانية': Duration(seconds: 30),
    'دقيقة': Duration(minutes: 1),
    '5 دقائق': Duration(minutes: 5),
    '15 دقيقة': Duration(minutes: 15),
  };

  // يحفظ قيم النموذج عند التنقل بين التبويبات (ولا يعيد تشغيل حركة الدخول).
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadSounds();
  }

  Future<void> _loadSounds() async {
    final st = StorageService.instance;
    final r = await st.getString(_kRingtone);
    final rt = await st.getString(_kRingtoneTitle);
    final v = await st.getString(_kVoice);
    final vt = await st.getString(_kVoiceTitle);
    if (!mounted) return;
    setState(() {
      _ringtone = r;
      _ringtoneTitle = rt;
      _voice = v;
      _voiceTitle = vt;
    });
  }

  Future<void> _setRingtone(String value, String title) async {
    final st = StorageService.instance;
    await st.setString(_kRingtone, value);
    await st.setString(_kRingtoneTitle, title);
    QuickCallPrefs.sync(); // تتبع المكالمة السريعة النغمة الجديدة
    if (mounted) {
      setState(() {
        _ringtone = value;
        _ringtoneTitle = title;
      });
    }
  }

  Future<void> _setVoice(String value, String title) async {
    final st = StorageService.instance;
    await st.setString(_kVoice, value);
    await st.setString(_kVoiceTitle, title);
    QuickCallPrefs.sync();
    if (mounted) {
      setState(() {
        _voice = value;
        _voiceTitle = title;
      });
    }
  }

  Future<void> _chooseRingtone() async {
    final choice = await showAppSheet<String>(
      context: context,
      title: 'النغمة',
      options: const [
        AppSheetOption<String>(
          icon: Icons.music_note_rounded,
          label: 'نغمات النظام',
          value: 'system',
        ),
        AppSheetOption<String>(
          icon: Icons.folder_open_rounded,
          label: 'ملف صوتي من الجهاز',
          value: 'file',
        ),
        AppSheetOption<String>(
          icon: Icons.restore_rounded,
          label: 'الافتراضية',
          value: 'default',
        ),
      ],
    );
    if (choice == null) return;
    try {
      if (choice == 'default') {
        await _setRingtone('', '');
      } else if (choice == 'system') {
        final r = await NotificationService.instance.pickRingtone(_ringtone);
        if (r != null) await _setRingtone(r.value, r.title);
      } else {
        final r = await NotificationService.instance.pickAudioFile('ringtone');
        if (r != null) await _setRingtone(r.value, r.title);
      }
    } catch (_) {
      _toast('تعذّر اختيار النغمة');
    }
  }

  Future<void> _chooseVoice() async {
    final choice = await showAppSheet<String>(
      context: context,
      title: 'صوت المتصل',
      options: [
        const AppSheetOption<String>(
          icon: Icons.folder_open_rounded,
          label: 'اختيار ملف صوتي',
          value: 'file',
        ),
        if (_voice.isNotEmpty)
          const AppSheetOption<String>(
            icon: Icons.delete_outline_rounded,
            label: 'إزالة الصوت',
            value: 'clear',
            destructive: true,
          ),
      ],
    );
    if (choice == null) return;
    try {
      if (choice == 'clear') {
        await _setVoice('', '');
      } else {
        final r = await NotificationService.instance.pickAudioFile('voice');
        if (r != null) await _setVoice(r.value, r.title);
      }
    } catch (_) {
      _toast('تعذّر اختيار الملف');
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    super.dispose();
  }

  Future<void> _editDevice() async {
    final c = TextEditingController(text: _device);
    final v = await showAppDialog<String>(
      context: context,
      icon: Icons.smartphone_rounded,
      title: 'اسم الجهاز',
      content: AppInputField(controller: c),
      actions: [
        const AppDialogAction(
          label: 'إلغاء',
          kind: AppDialogActionKind.secondary,
        ),
        AppDialogAction(
          label: 'حفظ',
          kind: AppDialogActionKind.primary,
          onTap: (ctx) => Navigator.pop(ctx, c.text),
        ),
      ],
    );
    if (v != null && v.trim().isNotEmpty) setState(() => _device = v.trim());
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

  Future<void> _send() async {
    final name = _name.text.trim().isEmpty ? 'غير معروف' : _name.text.trim();
    final number = _number.text.trim();
    final delay = _delays[_delayLabel]!;
    final when = DateTime.now().add(delay);
    final id = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final outgoing = _kind == _kindOut;

    if (outgoing) {
      // المكالمة الصادرة لا ترنّ، هي سجل فقط، فتحتاج خيار السجل والإذن
      var on = false;
      var perm = false;
      try {
        on = await StorageService.instance.getCallLogEnabled();
        final st = await NotificationService.instance.status();
        perm = st['callLogPerm'] == true;
      } catch (_) {}
      if (!on || !perm) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text(
                  'فعّل «أدخل سجل مكالمات» من الإعدادات وامنح الإذن أولاً لإدراج مكالمة صادرة')));
        }
        return;
      }
    }

    await StorageService.instance.addItem(ScheduledItem(
      id: id,
      type: ItemType.call,
      name: name,
      number: number,
      time: when,
      vibrate: _vibrate,
      device: _device,
      repeatDays: _repeatDays,
      ringtone: _ringtone,
      voice: _voice,
      callKind: outgoing ? 'outgoing' : 'incoming',
      outSeconds: outgoing ? (_outDurations[_outDurLabel] ?? 60) : 0,
    ));

    // الجدولة والرنين يتمّان في الكود الأصلي (يعمل والتطبيق مغلق ويصمد بعد إعادة التشغيل)
    await NotificationService.instance.scheduleCall(
      id: id,
      name: name,
      number: number,
      device: _device,
      when: when,
      vibrate: _vibrate,
      ringtone: _ringtone,
      voice: _voice,
      callKind: outgoing ? 'outgoing' : 'incoming',
      outSeconds: outgoing ? (_outDurations[_outDurLabel] ?? 60) : 0,
      repeatDays: _repeatDays,
    );
    widget.onScheduled();
    if (!outgoing) {
      // آخر مكالمة واردة أرسلتها = بيانات المكالمة السريعة (إن لم تختر قالباً في الإعدادات)
      QuickCallPrefs.saveLast(
          name: name, number: number, device: _device, vibrate: _vibrate);
    }

    if (!mounted) return;
    if (outgoing) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(delay == Duration.zero
              ? 'أُدرجت مكالمة صادرة في السجل'
              : 'ستُدرج المكالمة الصادرة في السجل بعد $_delayLabel')));
    } else if (delay != Duration.zero) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ستصلك المكالمة بعد $_delayLabel')),
      );
    }
  }

  Future<void> _pickDelay() async {
    final v = await showOptionSheet<String>(
      context: context,
      title: 'التأخير',
      options: _delays.keys.toList(),
      selected: _delayLabel,
    );
    if (v != null && mounted) setState(() => _delayLabel = v);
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

  Future<void> _pickKind() async {
    final v = await showOptionSheet<String>(
      context: context,
      title: 'نوع المكالمة',
      options: const [_kindIn, _kindOut],
      selected: _kind,
    );
    if (v != null && mounted) setState(() => _kind = v);
  }

  Future<void> _pickOutDuration() async {
    final v = await showOptionSheet<String>(
      context: context,
      title: 'مدة المكالمة',
      options: _outDurations.keys.toList(),
      selected: _outDurLabel,
    );
    if (v != null && mounted) setState(() => _outDurLabel = v);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // مطلوب لـ AutomaticKeepAliveClientMixin
    final outgoing = _kind == _kindOut;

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
              kind: 'call',
              suggestTitle: () => _name.text.trim().isNotEmpty
                  ? _name.text.trim()
                  : _number.text.trim(),
              hasContent: () =>
                  _name.text.trim().isNotEmpty || _number.text.trim().isNotEmpty,
              current: (title) => FakeTemplate(
                title: title,
                name: _name.text.trim(),
                number: _number.text.trim(),
                device: _device,
                delay: _delayLabel,
              ),
              onApply: (t) {
                if (!mounted) return;
                setState(() {
                  _name.text = t.name;
                  _number.text = t.number;
                  if (t.device.isNotEmpty) _device = t.device;
                  if (_delays.containsKey(t.delay)) _delayLabel = t.delay;
                });
              },
            ),
          ),

          // ── الاسم والرقم ونوع الرقم ──
          FadeSlideIn(
            index: 0,
            child: Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  FieldRow(
                    controller: _name,
                    icon: Icons.person_rounded,
                    hint: 'غير معروف',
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
                    hint: 'رقم الهاتف',
                    ltr: true,
                    keyboardType: TextInputType.phone,
                    style: AppText.numeric,
                    trailing: PillSelect<String>(
                      value: _numberType,
                      options: _types,
                      onChanged: (v) => setState(() => _numberType = v),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── التأخير + نوع المكالمة (+ المدة للصادرة) + اسم الجهاز ──
          FadeSlideIn(
            index: 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader('تفاصيل المكالمة'),
                Panel(
                  onTap: _pickDelay,
                  child: SelectionRow(
                    icon: Icons.schedule_rounded,
                    title: 'التأخير',
                    value: _delayLabel,
                  ),
                ),
                Panel(
                  onTap: _pickRepeat,
                  child: SelectionRow(
                    icon: Icons.repeat_rounded,
                    title: 'التكرار',
                    value: repeatLabel(_repeatDays),
                  ),
                ),
              ],
            ),
          ),
          FadeSlideIn(
            index: 2,
            child: Panel(
              onTap: _pickKind,
              child: SelectionRow(
                icon: outgoing
                    ? Icons.call_made_rounded
                    : Icons.call_received_rounded,
                title: 'نوع المكالمة',
                value: _kind,
              ),
            ),
          ),
          AnimatedReveal(
            show: outgoing,
            child: Panel(
              onTap: _pickOutDuration,
              child: SelectionRow(
                icon: Icons.timer_rounded,
                title: 'مدة المكالمة',
                value: _outDurLabel,
              ),
            ),
          ),
          FadeSlideIn(
            index: 3,
            child: Panel(
              onTap: _editDevice,
              child: SelectionRow(
                icon: Icons.smartphone_rounded,
                title: 'اسم الجهاز',
                value: _device,
              ),
            ),
          ),

          // ── الصوت: صوت المتصل + النغمة + الاهتزاز ──
          FadeSlideIn(
            index: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader('الصوت'),
                Panel(
                  onTap: _chooseVoice,
                  child: SelectionRow(
                    icon: Icons.mic_rounded,
                    title: 'صوت المتصل',
                    value: _voiceTitle.isEmpty ? 'غير محدد' : _voiceTitle,
                    valueIsPlaceholder: _voiceTitle.isEmpty,
                  ),
                ),
              ],
            ),
          ),
          FadeSlideIn(
            index: 5,
            child: Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  TapRow(
                    onTap: _chooseRingtone,
                    child: SelectionRow(
                      icon: Icons.music_note_rounded,
                      title: 'النغمة',
                      value: _ringtoneTitle.isEmpty
                          ? 'الافتراضية'
                          : _ringtoneTitle,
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
            index: 6,
            child: SendButton(
                onPressed: _send, label: 'اتصال', icon: Icons.call_rounded),
          ),
        ],
      ),
    );
  }
}
