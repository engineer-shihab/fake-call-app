import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design/developer.dart';
import '../services/notification_service.dart';
import '../theme.dart';

/// سطر تواصل واحد: أيقونة + اسم الوسيلة + القيمة المعروضة + الرابط الذي يُفتح.
class _Contact {
  final IconData icon;
  final String label;
  final String display; // ما يظهر ويُنسخ
  final String url; // ما يُفتح
  const _Contact(this.icon, this.label, this.display, this.url);
}

/// يبني قائمة وسائل التواصل من developer.dart (الحقول الفارغة تُهمل).
List<_Contact> _contacts() {
  String clean(String s) => s.trim().replaceAll('@', '');
  final out = <_Contact>[];

  final wa = kDevWhatsapp.replaceAll(RegExp(r'[^0-9]'), '');
  if (wa.isNotEmpty) {
    out.add(_Contact(Icons.chat_rounded, 'واتساب', '+$wa', 'https://wa.me/$wa'));
  }
  final tg = clean(kDevTelegram);
  if (tg.isNotEmpty) {
    out.add(_Contact(Icons.send_rounded, 'تيليجرام', '@$tg', 'https://t.me/$tg'));
  }
  final ig = clean(kDevInstagram);
  if (ig.isNotEmpty) {
    out.add(_Contact(Icons.camera_alt_rounded, 'إنستغرام', '@$ig',
        'https://instagram.com/$ig'));
  }
  final x = clean(kDevX);
  if (x.isNotEmpty) {
    out.add(_Contact(Icons.alternate_email_rounded, 'X (تويتر)', '@$x',
        'https://x.com/$x'));
  }
  final gh = clean(kDevGithub);
  if (gh.isNotEmpty) {
    out.add(_Contact(Icons.code_rounded, 'GitHub', gh, 'https://github.com/$gh'));
  }
  final mail = kDevEmail.trim();
  if (mail.isNotEmpty) {
    out.add(_Contact(
        Icons.mail_rounded, 'البريد الإلكتروني', mail, 'mailto:$mail'));
  }
  final site = kDevWebsite.trim();
  if (site.isNotEmpty) {
    out.add(_Contact(Icons.language_rounded, 'الموقع',
        site.replaceFirst(RegExp(r'^https?://'), ''), site));
  }
  return out;
}

/// حول المطوّر: بطاقة تعريف + وسائل التواصل (تفتح التطبيق المناسب، ونسخ بضغطة).
class AboutDeveloperScreen extends StatelessWidget {
  const AboutDeveloperScreen({super.key});

  Future<void> _open(BuildContext context, _Contact c) async {
    var ok = false;
    try {
      ok = await NotificationService.instance.openUrl(c.url);
    } catch (_) {}
    if (ok || !context.mounted) return;
    // لا يوجد تطبيق يفتح الرابط: ننسخ القيمة بدل أن نفشل بصمت
    await Clipboard.setData(ClipboardData(text: c.display));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تعذّر فتح ${c.label}، نُسخت القيمة للحافظة')),
    );
  }

  Future<void> _copy(BuildContext context, _Contact c) async {
    await Clipboard.setData(ClipboardData(text: c.display));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم نسخ ${c.label}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final contacts = _contacts();
    final name = kDevName.trim();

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
                            Text('حول المطوّر', style: AppText.display),
                            Text('تواصل معي واقترح ما تريد',
                                style: AppText.caption),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.xl,
                        AppSpacing.sm, AppSpacing.xl, AppSpacing.huge),
                    children: [
                      // ── بطاقة التعريف ──
                      FadeSlideIn(
                        index: 0,
                        child: Panel(
                          padding: const EdgeInsets.fromLTRB(AppSpacing.xl,
                              AppSpacing.xxl, AppSpacing.xl, AppSpacing.xxl),
                          child: Column(
                            children: [
                              _Avatar(name: name),
                              const SizedBox(height: AppSpacing.lg),
                              Text(
                                name.isEmpty ? 'المطوّر' : name,
                                textAlign: TextAlign.center,
                                style: AppText.title,
                              ),
                              if (kDevRole.trim().isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  kDevRole,
                                  textAlign: TextAlign.center,
                                  style: AppText.caption.copyWith(
                                      color: AppColors.goldLight),
                                ),
                              ],
                              if (kDevBio.trim().isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  kDevBio,
                                  textAlign: TextAlign.center,
                                  style: AppText.body.copyWith(
                                      color: AppColors.textSoft, height: 1.8),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),

                      // ── وسائل التواصل ──
                      FadeSlideIn(
                        index: 1,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SectionHeader('تواصل معي'),
                            if (contacts.isEmpty)
                              Panel(
                                padding: const EdgeInsets.all(AppSpacing.lg),
                                child: Text(
                                  'لم تُضف وسائل التواصل بعد. عدّلها من ملف lib/design/developer.dart.',
                                  style: AppText.caption,
                                ),
                              )
                            else
                              Panel(
                                padding: EdgeInsets.zero,
                                child: Column(
                                  children: [
                                    for (var i = 0; i < contacts.length; i++) ...[
                                      if (i > 0)
                                        const Divider(
                                            height: 1,
                                            indent: 72,
                                            endIndent: 16),
                                      SettingRow(
                                        icon: contacts[i].icon,
                                        title: contacts[i].label,
                                        // \u200E يثبّت اتجاه القيمة (حساب/رقم/بريد) من اليسار
                                        subtitle: '\u200E${contacts[i].display}',
                                        showChevron: false,
                                        onTap: () => _open(context, contacts[i]),
                                        trailing: IconButton(
                                          tooltip: 'نسخ',
                                          icon: Icon(Icons.copy_rounded,
                                              size: 20,
                                              color: AppColors.textMuted),
                                          onPressed: () =>
                                              _copy(context, contacts[i]),
                                        ),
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
                        index: 2,
                        child: Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.lg),
                          child: Column(
                            children: [
                              const BrandMark(size: 52),
                              const SizedBox(height: AppSpacing.md),
                              Text(kAppTitle, style: AppText.titleSmall),
                              Text(kAppTagline, style: AppText.caption),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                'ملاحظاتك واقتراحاتك تساعدني على تطوير التطبيق.',
                                textAlign: TextAlign.center,
                                style: AppText.caption,
                              ),
                            ],
                          ),
                        ),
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
}

/// دائرة بالحرف الأول من الاسم (أو أيقونة إن لم يُكتب اسم).
class _Avatar extends StatelessWidget {
  final String name;
  const _Avatar({required this.name});

  @override
  Widget build(BuildContext context) {
    String? initial;
    if (name.isNotEmpty) {
      final ch = String.fromCharCode(name.runes.first);
      if (RegExp(r'\p{L}', unicode: true).hasMatch(ch)) initial = ch;
    }
    return Container(
      width: 92,
      height: 92,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppGradients.gold,
        boxShadow: const [
          BoxShadow(
            color: Color(0x33D4AF6A),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: initial == null
          ? const Icon(Icons.person_rounded, size: 48, color: Color(0xFF1A1405))
          : Text(
              initial,
              style: AppText.display.copyWith(
                  fontSize: 40, color: const Color(0xFF1A1405), height: 1.2),
            ),
    );
  }
}
