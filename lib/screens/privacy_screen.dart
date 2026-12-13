import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// سياسة الخصوصية: شاشة محلية بالكامل (لا إنترنت، لا حساب).
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const List<_Section> _sections = [
    _Section(
      icon: Icons.phone_android_rounded,
      title: 'كل بياناتك تبقى على جهازك',
      body:
          'لا يرسل التطبيق أي بيانات إلى أي خادم، ولا يتصل بالإنترنت، ولا يطلب '
          'إذن الإنترنت في نسخته النهائية، ولا يحتوي على إعلانات أو أدوات '
          'تحليل أو تتبّع. لا يوجد حساب ولا تسجيل دخول.',
    ),
    _Section(
      icon: Icons.storage_rounded,
      title: 'ما الذي يُحفظ على الجهاز',
      body:
          'يحفظ التطبيق محلياً فقط: المكالمات والرسائل المجدولة، والقوالب '
          'المحفوظة، وإعداداتك (المظهر، المكالمة السريعة، الهز، سجل المكالمات)، '
          'والنغمات أو الملفات الصوتية التي تختارها. وإذا فعّلت قفل التطبيق '
          'تُحفظ كلمة السر مشفّرة بصيغة لا يمكن استرجاعها (تجزئة مع ملح)، '
          'وتُستخدم البصمة عبر نظام أندرويد دون أن يطّلع التطبيق على بصمتك.',
    ),
    _Section(
      icon: Icons.sms_rounded,
      title: 'الرسائل وسجل المكالمات الوهمية',
      body:
          'عند تفعيلك لذلك فقط، يُدرج التطبيق رسائل ومكالمات وهمية في صندوق '
          'الرسائل وسجل المكالمات في هاتفك نفسه. هذه السجلات حقيقية داخل '
          'هاتفك، وهي تحت تحكمك: يمكنك حذفها من تطبيقي الرسائل والهاتف. '
          'ولا يخرج شيء منها خارج الجهاز. ويشترط أندرويد على أي تطبيق رسائل '
          'افتراضي طلب صلاحيات الرسائل، لكن هذا التطبيق لا يقرأ رسائلك '
          'الحقيقية ولا يرسل أي رسالة.',
    ),
    _Section(
      icon: Icons.verified_user_rounded,
      title: 'الأذونات ولماذا تُطلب',
      body:
          'الإشعارات وملء الشاشة والعرض فوق التطبيقات: لإظهار المكالمة '
          'والرسالة. المنبّهات الدقيقة وتجاهل تحسين البطارية: لدقة التوقيت '
          'والتطبيق مغلق. تطبيق الرسائل الافتراضي: لإدراج الرسائل في '
          'الصندوق. سجل المكالمات: لإدراج المكالمة في السجل. الاهتزاز '
          'والصوت: للرنين. البصمة: لقفل التطبيق. لا يقرأ التطبيق جهات '
          'اتصالك؛ عند اختيار جهة يستعمل منتقي النظام الذي يعطيه جهة واحدة '
          'تختارها أنت فقط.',
    ),
    _Section(
      icon: Icons.share_rounded,
      title: 'الإبلاغ عن مشكلة',
      body:
          'عند اختيارك «الإبلاغ عن مشكلة» يجهّز التطبيق نصاً يحوي نسخة '
          'التطبيق ونوع الجهاز وحالة الأذونات، ويفتح نافذة المشاركة. لا يُرسل '
          'شيء إلا إذا اخترت أنت التطبيق ثم ضغطت إرسال، ويمكنك تعديل النص '
          'قبل ذلك. لا يتضمن التقرير أرقاماً ولا أسماء ولا رسائل.',
    ),
    _Section(
      icon: Icons.open_in_new_rounded,
      title: 'روابط التواصل مع المطوّر',
      body:
          'شاشة «حول المطوّر» تحوي روابط (واتساب، تيليجرام...). عند ضغطك على '
          'رابط يفتحه هاتفك في التطبيق المناسب، أما التطبيق نفسه فلا يتصل '
          'بأي خادم ولا يرسل شيئاً. يمكنك أيضاً نسخ القيمة دون فتحها.',
    ),
    _Section(
      icon: Icons.delete_sweep_rounded,
      title: 'حذف بياناتك',
      body:
          'يمكنك حذف كل ما يحفظه التطبيق بإزالته من الهاتف، أو من إعدادات '
          'النظام ← التطبيقات ← التخزين ← «مسح البيانات». أما الرسائل '
          'والمكالمات التي أُدرجت في تطبيقي الرسائل والهاتف فتُحذف منهما.',
    ),
    _Section(
      icon: Icons.info_outline_rounded,
      title: 'تنبيه',
      body:
          'هذا التطبيق للمحاكاة والاستعمال الشخصي، ولا يجري اتصالاً حقيقياً '
          'عبر شبكة الاتصالات. استعمله بمسؤولية وبما لا يخالف القانون '
          'ولا يضرّ بالآخرين.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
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
                            Text('سياسة الخصوصية', style: AppText.display),
                            Text('بياناتك تبقى على جهازك فقط',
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
                      for (var i = 0; i < _sections.length; i++)
                        FadeSlideIn(
                          key: ValueKey<int>(i),
                          index: i < 4 ? i : 4,
                          child: _SectionCard(_sections[i]),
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

class _Section {
  final IconData icon;
  final String title;
  final String body;
  const _Section(
      {required this.icon, required this.title, required this.body});
}

class _SectionCard extends StatelessWidget {
  final _Section s;
  const _SectionCard(this.s);

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(icon: s.icon, size: 40),
              const SizedBox(width: 12),
              Expanded(child: Text(s.title, style: AppText.titleSmall)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            s.body,
            style: AppText.body.copyWith(color: AppColors.textSoft, height: 1.8),
          ),
        ],
      ),
    );
  }
}
