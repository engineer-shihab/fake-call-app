import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// جسر التحكم بالمكالمة الحقيقية (الخدمة الأصلية هي المالك للحالة والصوت).
class CallBridge {
  static const MethodChannel _ch = MethodChannel('fakecall/call');

  static void listen(void Function(Map<String, dynamic>) cb) {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'state' && call.arguments is Map) {
        cb(Map<String, dynamic>.from(call.arguments as Map));
      }
    });
  }

  static Future<Map<String, dynamic>?> getState() async {
    final r = await _ch.invokeMethod('getState');
    return r == null ? null : Map<String, dynamic>.from(r as Map);
  }

  static Future<void> answer() => _ch.invokeMethod('answer');
  static Future<void> end() => _ch.invokeMethod('end');
  static Future<void> speaker(bool on) => _ch.invokeMethod('speaker', on);
  static Future<void> mute(bool on) => _ch.invokeMethod('mute', on);
}

// ─────────────────────────────────────────────────────────────
//  ألوان الشاشة: محايدة عن قصد (بلا هوية التطبيق)
// ─────────────────────────────────────────────────────────────
const Color _kBg = Color(0xFF111111); // = call_bg في res/values/call_styles.xml
const Color _kAccept = Color(0xFF34B759);
const Color _kDecline = Color(0xFFE5453B);
const Color _kTextPrimary = Color(0xFFFFFFFF);
const Color _kTextSecondary = Color(0xB3FFFFFF); // أبيض 70%
const Color _kTextTertiary = Color(0x99FFFFFF); // أبيض 60%
const Color _kToggleOff = Color(0x24FFFFFF); // أبيض 14%

/// نمط نص بلا تباعد أحرف: نمط Material الافتراضي يضيف letterSpacing موجباً
/// فيقطع اتصال الحروف العربية، لذلك نثبّته على 0 في نقطة واحدة هي هذه الدالة.
TextStyle _t(double size, Color color,
    {FontWeight weight = FontWeight.w400, double height = 1.4}) {
  return TextStyle(
    fontSize: size,
    color: color,
    fontWeight: weight,
    height: height,
    letterSpacing: 0,
    decoration: TextDecoration.none,
  );
}

final RegExp _numberLike = RegExp(r'^[\d\s+\-().#*]+$');
final RegExp _letter = RegExp(r'\p{L}', unicode: true);

const List<Color> _avatarPalette = [
  Color(0xFF3F6E8C),
  Color(0xFF6B5B95),
  Color(0xFF3F8F7B),
  Color(0xFF8C5A3F),
  Color(0xFF8A4F7D),
  Color(0xFF55803F),
];

class IncomingCallScreen extends StatefulWidget {
  const IncomingCallScreen({super.key});

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen>
    with TickerProviderStateMixin {
  Map<String, dynamic> _s = {};
  bool _loaded = false;
  Timer? _clock;

  /// يُحدَّث كل ثانية بعد الرد؛ يعيد بناء نص المؤقت فقط وليس الشاشة كلها.
  final ValueNotifier<int> _tick = ValueNotifier<int>(0);

  /// دخول الشاشة (مرة واحدة).
  late final AnimationController _enter;
  late final Animation<double> _headAnim;
  late final Animation<double> _avatarAnim;
  late final Animation<double> _btnAnim;

  /// نبضة خفيفة وحيدة حول زر الرد؛ تتوقف نهائياً بمجرد الرد.
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 650));
    _headAnim = CurvedAnimation(
        parent: _enter,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOutCubic));
    _avatarAnim = CurvedAnimation(
        parent: _enter,
        curve: const Interval(0.1, 0.75, curve: Curves.easeOutCubic));
    _btnAnim = CurvedAnimation(
        parent: _enter,
        curve: const Interval(0.35, 1.0, curve: Curves.easeOutCubic));
    _pulse = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1700));

    CallBridge.listen(_apply);
    CallBridge.getState().then((m) {
      if (m != null) _apply(m);
    });
  }

  void _apply(Map<String, dynamic> m) {
    if (!mounted) return;
    final first = !_loaded;
    setState(() {
      _s = m;
      _loaded = true;
    });
    if (first) _enter.forward();

    if (_answered) {
      // الرد تم: أوقف النبضة، وشغّل المؤقت مرة واحدة
      if (_pulse.isAnimating) _pulse.stop();
      _clock ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) _tick.value++;
      });
    } else if (first && !_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  bool get _answered => _s['state'] == 'answered';
  bool get _speaker => _s['speaker'] == true;
  bool get _muted => _s['muted'] == true;

  @override
  void dispose() {
    _clock?.cancel();
    _tick.dispose();
    _enter.dispose();
    _pulse.dispose();
    super.dispose();
  }

  String _timerText() {
    final at = (_s['answeredAt'] as num?)?.toInt() ?? 0;
    final secs = at == 0
        ? 0
        : ((DateTime.now().millisecondsSinceEpoch - at) / 1000)
            .floor()
            .clamp(0, 359999);
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _toggleSpeaker() {
    setState(() => _s = {..._s, 'speaker': !_speaker});
    CallBridge.speaker(_s['speaker'] == true);
  }

  void _toggleMute() {
    setState(() => _s = {..._s, 'muted': !_muted});
    CallBridge.mute(_s['muted'] == true);
  }

  // ───────────────────────── بناء الواجهة ─────────────────────────

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(backgroundColor: _kBg);
    }

    final rawName = ((_s['name'] as String?) ?? '').trim();
    final number = ((_s['number'] as String?) ?? '').trim();
    final unknown =
        rawName.isEmpty || rawName == 'غير معروف' || _numberLike.hasMatch(rawName);

    // المتصل غير المحفوظ: الرقم هو العنوان (كما في الهاتف الحقيقي)
    final String title;
    if (unknown) {
      if (number.isNotEmpty) {
        title = number;
      } else {
        title = rawName.isEmpty ? 'غير معروف' : rawName;
      }
    } else {
      title = rawName;
    }
    final titleIsNumber = _numberLike.hasMatch(title);
    final subtitle =
        (!unknown && number.isNotEmpty && number != rawName) ? number : '';

    // لا نتبع تكبير خط النظام بلا حدود حتى لا ينكسر التخطيط
    final mq = MediaQuery.of(context);
    final scaler = mq.textScaler.clamp(minScaleFactor: 0.9, maxScaleFactor: 1.15);

    return MediaQuery(
      data: mq.copyWith(textScaler: scaler),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: _kBg,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: PopScope(
          canPop: false,
          child: Scaffold(
            backgroundColor: _kBg,
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, box) {
                  // شاشات قصيرة / وضع أفقي: نضغط الفراغات، وإن لم يكفِ نسمح بالتمرير
                  final compact = box.maxHeight < 600;
                  final topGap = compact ? 14.0 : 36.0;
                  final bottomGap = compact ? 16.0 : 44.0;
                  final controlsH = compact ? 214.0 : 236.0;
                  return SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: IntrinsicHeight(
                        child: Column(
                          children: [
                            SizedBox(height: topGap),
                            _fadeSlide(
                              _headAnim,
                              const Offset(0, -0.12),
                              _header(title, titleIsNumber, subtitle),
                            ),
                            Expanded(
                              child: Center(
                                child: FadeTransition(
                                  opacity: _avatarAnim,
                                  child: ScaleTransition(
                                    scale: Tween<double>(begin: 0.88, end: 1.0)
                                        .animate(_avatarAnim),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: _avatar(title, unknown),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            _fadeSlide(
                              _btnAnim,
                              const Offset(0, 0.25),
                              SizedBox(
                                height: controlsH,
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 260),
                                  switchInCurve: Curves.easeOut,
                                  switchOutCurve: Curves.easeIn,
                                  child: _answered
                                      ? _inCallControls()
                                      : _incomingControls(),
                                ),
                              ),
                            ),
                            SizedBox(height: bottomGap),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _fadeSlide(Animation<double> a, Offset from, Widget child) {
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween<Offset>(begin: from, end: Offset.zero).animate(a),
        child: child,
      ),
    );
  }

  // ───────────────────────── الترويسة ─────────────────────────

  Widget _header(String title, bool titleIsNumber, String subtitle) {
    Widget titleText = Text(
      title,
      textAlign: TextAlign.center,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: _t(34, _kTextPrimary, height: 1.3),
    );
    if (titleIsNumber) {
      titleText =
          Directionality(textDirection: TextDirection.ltr, child: titleText);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          titleText,
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 4),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                subtitle,
                textAlign: TextAlign.center,
                style: _t(19, _kTextSecondary, height: 1.4),
              ),
            ),
          ],
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _answered
                ? ValueListenableBuilder<int>(
                    key: const ValueKey('timer'),
                    valueListenable: _tick,
                    builder: (_, __, ___) => Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        _timerText(),
                        style: _t(18, _kTextSecondary).copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  )
                : Text(
                    'مكالمة واردة',
                    key: const ValueKey('label'),
                    style: _t(17, _kTextTertiary),
                  ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── الصورة الرمزية ─────────────────────────

  Widget _avatar(String title, bool unknown) {
    const double d = 132;
    String? initial;
    if (!unknown && title.isNotEmpty) {
      final ch = String.fromCharCode(title.runes.first);
      if (_letter.hasMatch(ch)) initial = ch;
    }

    if (initial == null) {
      return Container(
        width: d,
        height: d,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFF3A3A3C),
        ),
        alignment: Alignment.center,
        child: const Icon(Icons.person, size: 82, color: Color(0xFFB8B8BC)),
      );
    }

    var h = 0;
    for (final r in title.runes) {
      h = (h * 31 + r) & 0x7fffffff;
    }
    final color = _avatarPalette[h % _avatarPalette.length];
    return Container(
      width: d,
      height: d,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: _t(56, _kTextPrimary, height: 1.2),
      ),
    );
  }

  // ───────────────────────── أزرار قبل الرد ─────────────────────────

  Widget _incomingControls() {
    return Align(
      key: const ValueKey('incoming'),
      alignment: Alignment.bottomCenter,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _labeledRound(
            icon: Icons.call_end,
            color: _kDecline,
            label: 'رفض',
            semantics: 'رفض المكالمة',
            onTap: CallBridge.end,
          ),
          _labeledRound(
            icon: Icons.call,
            color: _kAccept,
            label: 'رد',
            semantics: 'رد على المكالمة',
            onTap: CallBridge.answer,
            pulse: true,
          ),
        ],
      ),
    );
  }

  Widget _labeledRound({
    required IconData icon,
    required Color color,
    required String label,
    required String semantics,
    required VoidCallback onTap,
    bool pulse = false,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 76,
          height: 76,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              if (pulse)
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: _pulse,
                        builder: (_, __) {
                          final t = Curves.easeOut.transform(_pulse.value);
                          return Transform.scale(
                            scale: 1.0 + 0.5 * t,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: color.withValues(alpha: 0.42 * (1 - t)),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              _CircleButton(
                diameter: 76,
                color: color,
                icon: icon,
                iconColor: Colors.white,
                iconSize: 36,
                semantics: semantics,
                onTap: onTap,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(label, style: _t(15, _kTextSecondary)),
      ],
    );
  }

  // ───────────────────────── أزرار بعد الرد ─────────────────────────

  Widget _inCallControls() {
    return Column(
      key: const ValueKey('incall'),
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _toggle(
              icon: _muted ? Icons.mic_off : Icons.mic_none,
              label: 'كتم',
              on: _muted,
              onTap: _toggleMute,
            ),
            _toggle(
              icon: Icons.volume_up,
              label: 'مكبّر الصوت',
              on: _speaker,
              onTap: _toggleSpeaker,
            ),
          ],
        ),
        const SizedBox(height: 34),
        const _CircleButton(
          diameter: 76,
          color: _kDecline,
          icon: Icons.call_end,
          iconColor: Colors.white,
          iconSize: 36,
          semantics: 'إنهاء المكالمة',
          onTap: CallBridge.end,
        ),
      ],
    );
  }

  Widget _toggle({
    required IconData icon,
    required String label,
    required bool on,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: 110,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CircleButton(
            diameter: 64,
            color: on ? Colors.white : _kToggleOff,
            icon: icon,
            iconColor: on ? _kBg : Colors.white,
            iconSize: 28,
            semantics: label,
            selected: on,
            onTap: onTap,
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _t(14, _kTextSecondary),
          ),
        ],
      ),
    );
  }
}

/// زر دائري مع انكماش خفيف عند اللمس (حركة ضمنية، بلا تكلفة).
class _CircleButton extends StatefulWidget {
  const _CircleButton({
    required this.diameter,
    required this.color,
    required this.icon,
    required this.iconColor,
    required this.iconSize,
    required this.semantics,
    required this.onTap,
    this.selected,
  });

  final double diameter;
  final Color color;
  final IconData icon;
  final Color iconColor;
  final double iconSize;
  final String semantics;
  final VoidCallback onTap;
  final bool? selected;

  @override
  State<_CircleButton> createState() => _CircleButtonState();
}

class _CircleButtonState extends State<_CircleButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semantics,
      selected: widget.selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.92 : 1.0,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          child: Container(
            width: widget.diameter,
            height: widget.diameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color,
            ),
            alignment: Alignment.center,
            child: Icon(widget.icon,
                size: widget.iconSize, color: widget.iconColor),
          ),
        ),
      ),
    );
  }
}
