import 'package:flutter/material.dart';

import '../theme.dart';
import 'app_lock.dart';

/// صف يوضع في شاشة الإعدادات ويفتح شاشة «القفل والخصوصية».
class AppLockSettingsTile extends StatelessWidget {
  const AppLockSettingsTile({super.key});

  @override
  Widget build(BuildContext context) {
    final lock = AppLock.instance;
    return ListenableBuilder(
      listenable: lock,
      builder: (context, _) {
        final value = !lock.enabled
            ? 'غير مفعّل'
            : (lock.bioUsable ? 'كلمة سر + بصمة' : 'كلمة سر');
        return Panel(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const LockSettingsScreen()),
          ),
          child: SelectionRow(
            icon: Icons.lock_rounded,
            title: 'القفل والخصوصية',
            value: value,
          ),
        );
      },
    );
  }
}

class LockSettingsScreen extends StatefulWidget {
  const LockSettingsScreen({super.key});

  @override
  State<LockSettingsScreen> createState() => _LockSettingsScreenState();
}

class _LockSettingsScreenState extends State<LockSettingsScreen> {
  final AppLock _lock = AppLock.instance;

  static const Map<String, int> _timeouts = {
    'فوراً': 0,
    '30 ثانية': 30,
    'دقيقة': 60,
    '5 دقائق': 300,
  };

  String _timeoutLabel() {
    for (final e in _timeouts.entries) {
      if (e.value == _lock.timeoutSec) return e.key;
    }
    return '${_lock.timeoutSec} ثانية';
  }

  void _toast(String m) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  void initState() {
    super.initState();
    _lock.refresh(); // حالة البصمة قد تتغير إن سجّل المستخدم بصمة بعد آخر فتح
  }

  Future<bool> _askVerify(String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _PasswordDialog(title: title, create: false),
    );
    return ok == true;
  }

  Future<bool> _askCreate(String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _PasswordDialog(title: title, create: true),
    );
    return ok == true;
  }

  Future<void> _toggleEnabled(bool v) async {
    if (v) {
      if (!_lock.hasPassword) {
        if (!await _askCreate('إنشاء كلمة سر')) return;
      }
      await _lock.setEnabled(true);
      if (mounted) _toast('تم تفعيل القفل');
    } else {
      if (!await _askVerify('أدخل كلمة السر لإيقاف القفل')) return;
      await _lock.clearAll();
      if (mounted) _toast('تم إيقاف القفل وحذف كلمة السر');
    }
  }

  Future<void> _changePassword() async {
    if (!await _askVerify('كلمة السر الحالية')) return;
    if (!mounted) return;
    if (await _askCreate('كلمة السر الجديدة') && mounted) {
      _toast('تم تغيير كلمة السر');
    }
  }

  Future<void> _toggleBio(bool v) async {
    if (!v) {
      await _lock.setBiometric(false);
      return;
    }
    final r = await _lock.authBiometric();
    if (!mounted) return;
    if (r == 'ok') {
      await _lock.setBiometric(true);
    } else {
      _toast('لم يتم التحقق من البصمة');
    }
  }

  Future<void> _pickTimeout() async {
    final v = await showOptionSheet<String>(
      context: context,
      title: 'القفل التلقائي',
      options: _timeouts.keys.toList(),
      selected: _timeoutLabel(),
    );
    if (v != null) await _lock.setTimeout(_timeouts[v]!);
  }

  String _bioSubtitle() {
    switch (_lock.bioStatus) {
      case 'ok':
        return 'افتح التطبيق بلمسة البصمة، وكلمة السر تبقى بديلاً';
      case 'none_enrolled':
        return 'لا توجد بصمة مسجّلة في الهاتف. سجّلها من إعدادات أندرويد أولاً';
      default:
        return 'البصمة غير متاحة على هذا الجهاز';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _lock,
          builder: (context, _) {
            final on = _lock.enabled;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.xl,
                      AppSpacing.md, AppSpacing.xl, AppSpacing.sm),
                  child: Row(
                    children: [
                      HeaderIconButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'رجوع',
                        onPressed: () => Navigator.maybePop(context),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                          child: Text('القفل والخصوصية',
                              style: AppText.title)),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.xl,
                        AppSpacing.sm, AppSpacing.xl, AppSpacing.xxl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FadeSlideIn(
                          index: 0,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SectionHeader('القفل'),
                              Panel(
                                padding: EdgeInsets.zero,
                                child: Column(
                                  children: [
                                    _Tile(
                                      icon: Icons.lock_rounded,
                                      title: 'تفعيل القفل',
                                      subtitle:
                                          'يطلب كلمة السر عند فتح التطبيق',
                                      trailing: Switch(
                                          value: on, onChanged: _toggleEnabled),
                                      onTap: () => _toggleEnabled(!on),
                                    ),
                                    if (on && _lock.hasPassword) ...[
                                      const Divider(
                                          height: 1, indent: 72, endIndent: 16),
                                      _Tile(
                                        icon: Icons.key_rounded,
                                        title: 'تغيير كلمة السر',
                                        trailing: Icon(
                                            Icons.chevron_left_rounded,
                                            size: 26,
                                            color: AppColors.textFaint),
                                        onTap: _changePassword,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        FadeSlideIn(
                          index: 1,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SectionHeader('البصمة'),
                              Panel(
                                padding: EdgeInsets.zero,
                                child: _Tile(
                                  icon: Icons.fingerprint_rounded,
                                  title: 'فتح بالبصمة',
                                  subtitle: on
                                      ? _bioSubtitle()
                                      : 'فعّل القفل أولاً',
                                  enabled: on && _lock.bioAvailable,
                                  trailing: Switch(
                                    value: _lock.biometric,
                                    onChanged: (on && _lock.bioAvailable)
                                        ? _toggleBio
                                        : null,
                                  ),
                                  onTap: (on && _lock.bioAvailable)
                                      ? () => _toggleBio(!_lock.biometric)
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FadeSlideIn(
                          index: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SectionHeader('الخصوصية'),
                              Panel(
                                padding: EdgeInsets.zero,
                                child: Column(
                                  children: [
                                    _Tile(
                                      icon: Icons.timer_rounded,
                                      title: 'القفل التلقائي',
                                      subtitle: on
                                          ? _timeoutLabel()
                                          : 'فعّل القفل أولاً',
                                      enabled: on,
                                      trailing: Icon(
                                          Icons.chevron_left_rounded,
                                          size: 26,
                                          color: AppColors.textFaint),
                                      onTap: on ? _pickTimeout : null,
                                    ),
                                    const Divider(
                                        height: 1, indent: 72, endIndent: 16),
                                    _Tile(
                                      icon: Icons.visibility_off_rounded,
                                      title: 'إخفاء المحتوى',
                                      subtitle:
                                          'يمنع لقطات الشاشة ويُخفي معاينة التطبيق في قائمة التطبيقات الأخيرة',
                                      enabled: on,
                                      trailing: Switch(
                                        value: _lock.hideContent,
                                        onChanged: on
                                            ? (v) => _lock.setHideContent(v)
                                            : null,
                                      ),
                                      onTap: on
                                          ? () => _lock
                                              .setHideContent(!_lock.hideContent)
                                          : null,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (on) ...[
                          const SizedBox(height: AppSpacing.sm),
                          FadeSlideIn(
                            index: 3,
                            child: GoldButton(
                              label: 'قفل الآن',
                              icon: Icons.lock_rounded,
                              onPressed: () {
                                Navigator.maybePop(context);
                                _lock.lockNow();
                              },
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.xl),
                        FadeSlideIn(
                          index: 4,
                          child: Text(
                            'المكالمات والرسائل المجدولة تعمل كالمعتاد والتطبيق مقفل، فالقفل يحمي واجهة التطبيق فقط.\n'
                            'لا توجد وسيلة لاستعادة كلمة السر إن نسيتها: الحل الوحيد مسح بيانات التطبيق من إعدادات أندرويد، وهذا يحذف الجدول والإعدادات.',
                            style: AppText.caption,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// صف إعداد: أيقونة + عنوان + شرح (متعدد الأسطر) + عنصر في النهاية.
class _Tile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback? onTap;
  final bool enabled;

  const _Tile({
    required this.icon,
    required this.title,
    required this.trailing,
    this.subtitle,
    this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: Row(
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
                    style: AppText.bodyStrong.copyWith(
                        color: enabled ? AppColors.text : AppColors.textMuted),
                  ),
                  if (subtitle != null)
                    Text(subtitle!, style: AppText.caption),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            trailing,
          ],
        ),
      ),
    );
  }
}

/// حوار كلمة السر: إنشاء (جديدة + تأكيد) أو تحقق من الحالية. يُرجع true عند النجاح.
class _PasswordDialog extends StatefulWidget {
  final String title;
  final bool create;
  const _PasswordDialog({required this.title, required this.create});

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final TextEditingController _a = TextEditingController();
  final TextEditingController _b = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final lock = AppLock.instance;
    if (widget.create) {
      if (_a.text.length < 4) {
        setState(() => _error = 'كلمة السر 4 أحرف على الأقل');
        return;
      }
      if (_a.text != _b.text) {
        setState(() => _error = 'كلمتا السر غير متطابقتين');
        return;
      }
      setState(() {
        _busy = true;
        _error = null;
      });
      final ok = await lock.setPassword(_a.text);
      if (!mounted) return;
      if (ok) {
        Navigator.pop(context, true);
      } else {
        setState(() {
          _busy = false;
          _error = 'تعذّر حفظ كلمة السر';
        });
      }
    } else {
      if (_a.text.isEmpty) return;
      setState(() {
        _busy = true;
        _error = null;
      });
      final r = await lock.verify(_a.text);
      if (!mounted) return;
      if (r.ok) {
        Navigator.pop(context, true);
      } else {
        setState(() {
          _busy = false;
          _a.clear();
          _error = r.remainingMs > 0
              ? 'محاولات خاطئة كثيرة. انتظر ${(r.remainingMs / 1000).ceil()} ثانية'
              : 'كلمة السر غير صحيحة';
        });
      }
    }
  }

  InputDecoration _dec(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: AppText.body.copyWith(color: AppColors.textFaint),
        filled: true,
        fillColor: AppColors.surface1,
        contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.sm),
          borderSide: BorderSide(color: AppColors.hairlineStrong),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.sm),
          borderSide: BorderSide(color: AppColors.hairlineStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadii.sm),
          borderSide: BorderSide(color: AppColors.gold),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _a,
              autofocus: true,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              style: AppText.body,
              textInputAction:
                  widget.create ? TextInputAction.next : TextInputAction.done,
              onSubmitted: (_) {
                if (!widget.create) _submit();
              },
              decoration: _dec('كلمة السر'),
            ),
            if (widget.create) ...[
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _b,
                obscureText: true,
                enableSuggestions: false,
                autocorrect: false,
                style: AppText.body,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: _dec('تأكيد كلمة السر'),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(_error!,
                  style: AppText.caption.copyWith(color: AppColors.danger)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: const Text('تأكيد'),
        ),
      ],
    );
  }
}
