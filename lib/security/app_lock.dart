import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// نتيجة التحقق من كلمة السر.
class LockVerifyResult {
  final bool ok;

  /// إن كان أكبر من 0 فالمستخدم محظور مؤقتاً بسبب محاولات خاطئة كثيرة.
  final int remainingMs;
  const LockVerifyResult(this.ok, this.remainingMs);
}

/// حالة قفل التطبيق (كلمة سر + بصمة). التخزين والتحقق في الجانب الأصلي (LockChannel.kt).
class AppLock extends ChangeNotifier {
  AppLock._();
  static final AppLock instance = AppLock._();
  static const MethodChannel _ch = MethodChannel('fakecall/lock');

  bool ready = false;
  bool enabled = false;
  bool biometric = false;
  bool hideContent = false;
  bool hasPassword = false;
  int timeoutSec = 60;

  /// ok | none_enrolled | unavailable | unsupported
  String bioStatus = 'unavailable';

  bool locked = false;
  int epoch = 0;
  DateTime? lockoutUntil;
  DateTime? _backgroundAt;
  bool _authInProgress = false;

  bool get bioAvailable => bioStatus == 'ok';
  bool get bioUsable => enabled && biometric && bioAvailable;

  Future<void> init() async {
    await refresh(notify: false);
    locked = enabled && hasPassword;
    ready = true;
    notifyListeners();
  }

  Future<void> refresh({bool notify = true}) async {
    try {
      final m = Map<String, dynamic>.from(
          await _ch.invokeMethod('getConfig') as Map);
      enabled = m['enabled'] == true;
      biometric = m['biometric'] == true;
      hideContent = m['hideContent'] == true;
      hasPassword = m['hasPassword'] == true;
      timeoutSec = (m['timeoutSec'] as num?)?.toInt() ?? 60;
      bioStatus = (m['bioStatus'] as String?) ?? 'unavailable';
      final ms = (m['lockedMs'] as num?)?.toInt() ?? 0;
      lockoutUntil =
          ms > 0 ? DateTime.now().add(Duration(milliseconds: ms)) : null;
    } catch (_) {
      // القناة غير متاحة: يبقى القفل معطّلاً حتى لا يُحبس المستخدم خارج تطبيقه
      enabled = false;
    }
    if (notify) notifyListeners();
  }

  // ── القفل التلقائي عند الخروج ──

  void onBackground() {
    // نافذة البصمة قد توقف الواجهة لحظة: لا نعدّها خروجاً من التطبيق
    if (!enabled || !hasPassword || locked || _authInProgress) return;
    _backgroundAt ??= DateTime.now();
    if (timeoutSec == 0) lockNow();
  }

  void onForeground() {
    final at = _backgroundAt;
    _backgroundAt = null;
    if (!enabled || !hasPassword || locked || at == null) return;
    if (DateTime.now().difference(at).inSeconds >= timeoutSec) lockNow();
  }

  void lockNow() {
    if (!enabled || !hasPassword) return;
    locked = true;
    epoch++;
    FocusManager.instance.primaryFocus?.unfocus();
    notifyListeners();
  }

  void unlock() {
    locked = false;
    lockoutUntil = null;
    notifyListeners();
  }

  // ── العمليات ──

  Future<bool> setPassword(String pw) async {
    final ok = await _ch.invokeMethod<bool>('setPassword', {'pw': pw}) ?? false;
    if (ok) {
      hasPassword = true;
      lockoutUntil = null;
      notifyListeners();
    }
    return ok;
  }

  Future<LockVerifyResult> verify(String pw) async {
    try {
      final m = Map<String, dynamic>.from(
          await _ch.invokeMethod('verify', {'pw': pw}) as Map);
      final rem = (m['remainingMs'] as num?)?.toInt() ?? 0;
      lockoutUntil =
          rem > 0 ? DateTime.now().add(Duration(milliseconds: rem)) : null;
      return LockVerifyResult(m['ok'] == true, rem);
    } catch (_) {
      return const LockVerifyResult(false, 0);
    }
  }

  /// ok | cancel | error | unsupported
  Future<String> authBiometric() async {
    _authInProgress = true;
    try {
      return (await _ch.invokeMethod<String>('authBiometric')) ?? 'error';
    } catch (_) {
      return 'error';
    } finally {
      _authInProgress = false;
      _backgroundAt = null;
    }
  }

  Future<void> setEnabled(bool v) async {
    await _ch.invokeMethod('setEnabled', {'v': v});
    enabled = v;
    if (!v) locked = false;
    notifyListeners();
  }

  Future<void> setBiometric(bool v) async {
    await _ch.invokeMethod('setBiometric', {'v': v});
    biometric = v;
    notifyListeners();
  }

  Future<void> setTimeout(int sec) async {
    await _ch.invokeMethod('setTimeout', {'v': sec});
    timeoutSec = sec;
    notifyListeners();
  }

  Future<void> setHideContent(bool v) async {
    await _ch.invokeMethod('setHideContent', {'v': v});
    hideContent = v;
    notifyListeners();
  }

  /// إيقاف القفل نهائياً: يحذف كلمة السر ويعطّل البصمة.
  Future<void> clearAll() async {
    await _ch.invokeMethod('clearAll');
    enabled = false;
    biometric = false;
    hasPassword = false;
    locked = false;
    lockoutUntil = null;
    notifyListeners();
  }
}

/// يلفّ التطبيق كله (يوضع في MaterialApp.builder) فيغطي أي شاشة أو حوار عند القفل.
class LockGate extends StatefulWidget {
  final Widget child;
  const LockGate({super.key, required this.child});

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  final AppLock _lock = AppLock.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lock.init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _lock.onBackground();
    } else if (state == AppLifecycleState.resumed) {
      _lock.onForeground();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _lock,
      builder: (context, _) {
        if (!_lock.ready) {
          // لحظات قصيرة جداً أثناء قراءة الإعداد (خلفية الإقلاع نفسها)
          return ColoredBox(color: AppColors.bg);
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            ExcludeFocus(
              excluding: _lock.locked,
              child: ExcludeSemantics(
                excluding: _lock.locked,
                child: widget.child,
              ),
            ),
            Positioned.fill(
              child: AnimatedSwitcher(
                // يظهر القفل فوراً (دون تسريب المحتوى) ويتلاشى عند الفتح
                duration: Duration.zero,
                reverseDuration: const Duration(milliseconds: 200),
                child: _lock.locked
                    ? _LockOverlay(key: ValueKey<int>(_lock.epoch))
                    : const SizedBox.shrink(key: ValueKey<String>('open')),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LockOverlay extends StatelessWidget {
  const _LockOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    // الغلاف فوق Navigator فلا يوجد Overlay؛ حقل النص يحتاج واحداً
    return Overlay.wrap(child: const _LockView());
  }
}

class _LockView extends StatefulWidget {
  const _LockView();

  @override
  State<_LockView> createState() => _LockViewState();
}

class _LockViewState extends State<_LockView> {
  final AppLock _lock = AppLock.instance;
  final TextEditingController _pw = TextEditingController();
  final FocusNode _focus = FocusNode();
  bool _obscure = true;
  bool _busy = false;
  String? _error;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _startTickIfNeeded();
    if (_lock.bioUsable && !_lockedOut) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        if (!mounted) return;
        if (WidgetsBinding.instance.lifecycleState !=
            AppLifecycleState.resumed) {
          return;
        }
        _bio();
      });
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _pw.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _lockedOut {
    final u = _lock.lockoutUntil;
    return u != null && u.isAfter(DateTime.now());
  }

  int get _secondsLeft {
    final u = _lock.lockoutUntil;
    if (u == null) return 0;
    final ms = u.difference(DateTime.now()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  void _startTickIfNeeded() {
    _tick?.cancel();
    if (!_lockedOut) return;
    // مؤقت قصير العمر: يتوقف بمجرد انتهاء الحظر
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (!_lockedOut) t.cancel();
      setState(() {});
    });
  }

  Future<void> _bio() async {
    if (_busy) return;
    final r = await _lock.authBiometric();
    if (!mounted) return;
    if (r == 'ok') {
      _lock.unlock();
    } else if (r == 'error') {
      setState(() => _error = 'تعذّر التحقق بالبصمة، استخدم كلمة السر');
    }
  }

  Future<void> _submit() async {
    final text = _pw.text;
    if (text.isEmpty || _busy || _lockedOut) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await _lock.verify(text);
    if (!mounted) return;
    if (r.ok) {
      _lock.unlock();
      return;
    }
    setState(() {
      _busy = false;
      _pw.clear();
      _error = r.remainingMs > 0 ? null : 'كلمة السر غير صحيحة';
    });
    _startTickIfNeeded();
    HapticFeedback.heavyImpact();
  }

  @override
  Widget build(BuildContext context) {
    final out = _lockedOut;
    final message = out
        ? 'محاولات خاطئة كثيرة. انتظر $_secondsLeft ثانية'
        : _error;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.bg,
          gradient: AppGradients.backdrop,
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl, vertical: AppSpacing.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: BrandMark(size: 84)),
                    const SizedBox(height: AppSpacing.xl),
                    Text('التطبيق مقفل',
                        textAlign: TextAlign.center, style: AppText.display),
                    const SizedBox(height: AppSpacing.xs),
                    Text('أدخل كلمة السر للمتابعة',
                        textAlign: TextAlign.center, style: AppText.caption),
                    const SizedBox(height: AppSpacing.xxl),
                    Panel(
                      padding: EdgeInsets.zero,
                      child: Row(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.lg),
                            child: Icon(Icons.lock_rounded,
                                size: 22, color: AppColors.textMuted),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _pw,
                              focusNode: _focus,
                              enabled: !out,
                              obscureText: _obscure,
                              enableSuggestions: false,
                              autocorrect: false,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _submit(),
                              style: AppText.body,
                              decoration: InputDecoration(
                                hintText: 'كلمة السر',
                                hintStyle: AppText.body
                                    .copyWith(color: AppColors.textFaint),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                    vertical: 18),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: _obscure ? 'إظهار' : 'إخفاء',
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                            icon: Icon(
                              _obscure
                                  ? Icons.visibility_rounded
                                  : Icons.visibility_off_rounded,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AnimatedSize(
                      duration: AppMotion.normal,
                      curve: AppMotion.curve,
                      alignment: Alignment.topCenter,
                      child: message == null
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.only(
                                  top: AppSpacing.xs, bottom: AppSpacing.sm),
                              child: Text(
                                message,
                                textAlign: TextAlign.center,
                                style: AppText.caption
                                    .copyWith(color: AppColors.danger),
                              ),
                            ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    GoldButton(
                      label: 'فتح',
                      icon: Icons.lock_open_rounded,
                      onPressed: (_busy || out) ? null : _submit,
                    ),
                    if (_lock.bioUsable) ...[
                      const SizedBox(height: AppSpacing.md),
                      TextButton.icon(
                        onPressed: out ? null : _bio,
                        icon: const Icon(Icons.fingerprint_rounded, size: 26),
                        label: const Text('استخدام البصمة'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
