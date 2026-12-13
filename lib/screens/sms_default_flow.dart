import 'package:flutter/material.dart';

import '../services/notification_service.dart';
import '../theme.dart';

/// true أثناء تنفيذ خطوات إرسال رسالة وهمية، حتى لا تظهر نافذة "استعادة التطبيق السابق" في منتصفها.
bool smsFlowBusy = false;

// نص التحذير نفسه (مع تصحيح إملائي/نحوي طفيف)، مقسوم إلى مقدمة ونقاط وخاتمة
// ليُعرض بنقاط بمحاذاة معلّقة وارتفاع سطر مريح.
const String _warningIntro = 'عندما يصبح هذا التطبيق هو تطبيق الرسائل الافتراضي:';
const List<String> _warningItems = [
  'رسائلك النصية (SMS) الحقيقية الواردة يستقبلها هذا التطبيق ويحفظها في صندوق الهاتف، فتظهر في تطبيقك المعتاد، لكن إشعارها يظهر من هذا التطبيق.',
  'رسائل الوسائط (MMS) والصور الواردة لن تُستقبل ولن تُحفظ، أي أنها تضيع. لا تُبقِ التطبيق افتراضياً طويلاً.',
  'لا يرسل هذا التطبيق رسائل حقيقية. عند الضغط على رقم لمراسلته نحاول تحويل الطلب إلى تطبيقك السابق.',
  'ميزات مثل RCS والدردشة في تطبيق سامسونج للرسائل قد تتوقف مؤقتاً حتى تُعيده افتراضياً.',
];
const String _warningOutro =
    'بعد الانتهاء استعِد تطبيق الرسائل السابق (سأذكّرك بذلك).';

/// يعرض تحذير الآثار الجانبية ثم يطلب جعل التطبيق افتراضياً. يُرجع true إن أصبح افتراضياً.
Future<bool> requestDefaultSmsWithWarning(BuildContext context) async {
  final go = await showAppDialog<bool>(
    context: context,
    icon: Icons.warning_amber_rounded,
    tone: AppDialogTone.warning,
    title: 'تنبيه قبل الاستمرار',
    content: const AppBulletList(
      intro: _warningIntro,
      items: _warningItems,
      outro: _warningOutro,
    ),
    actions: const [
      AppDialogAction(
        label: 'إلغاء',
        kind: AppDialogActionKind.secondary,
        value: false,
      ),
      AppDialogAction(
        label: 'فهمت، تابع',
        kind: AppDialogActionKind.primary,
        value: true,
      ),
    ],
  );
  if (go != true) return false;
  final wasBusy = smsFlowBusy;
  smsFlowBusy = true;
  try {
    return await NotificationService.instance.requestDefaultSms();
  } catch (_) {
    return false;
  } finally {
    smsFlowBusy = wasBusy;
  }
}

/// نافذة إرشاد لاستعادة تطبيق الرسائل السابق.
Future<void> showRestoreSmsDialog(
    BuildContext context, Map<String, dynamic> st) async {
  final label = (st['smsPrevLabel'] as String?) ?? '';
  final sdk = (st['sdk'] as int?) ?? 0;
  final hasPrev = label.isNotEmpty;
  final svc = NotificationService.instance;

  final intro = sdk >= 29
      ? 'منذ أندرويد 10 لا يستطيع تطبيق أن يعيّن تطبيقاً آخر كافتراضي من تلقاء نفسه، لذلك الخطوات يدوية وسريعة:'
      : 'سأعرض لك نافذة النظام لتأكيد التغيير.';
  final step1 = hasPrev
      ? 'اضغط «فتح $label» ثم وافق على «تعيين كتطبيق الرسائل الافتراضي».'
      : 'افتح تطبيق رسائلك المعتاد ووافق على تعيينه افتراضياً.';
  const step2 =
      'أو من إعدادات الهاتف: التطبيقات ← اختيار التطبيقات الافتراضية ← تطبيق الرسائل ← اختر تطبيقك المعتاد.';

  await showAppDialog<void>(
    context: context,
    icon: Icons.restore_rounded,
    title: 'استعادة تطبيق الرسائل',
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppNote(
          icon: hasPrev ? Icons.sms_rounded : Icons.help_outline_rounded,
          warning: !hasPrev,
          text: hasPrev
              ? 'تطبيق الرسائل السابق: $label'
              : 'لم أتعرّف على تطبيق الرسائل السابق.',
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          intro,
          style: AppText.body.copyWith(color: AppColors.textSoft, height: 1.8),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppStepText(number: 1, text: step1),
        const SizedBox(height: AppSpacing.md),
        const AppStepText(number: 2, text: step2),
      ],
    ),
    actions: [
      AppDialogAction(
        label: 'لاحقاً',
        kind: AppDialogActionKind.quiet,
        onTap: (ctx) => Navigator.pop(ctx),
      ),
      AppDialogAction(
        label: 'إعدادات التطبيقات الافتراضية',
        kind: hasPrev
            ? AppDialogActionKind.secondary
            : AppDialogActionKind.primary,
        onTap: (ctx) async {
          Navigator.pop(ctx);
          try {
            await svc.restoreSms('settings');
          } catch (_) {}
        },
      ),
      if (hasPrev)
        AppDialogAction(
          label: 'فتح $label',
          kind: AppDialogActionKind.primary,
          onTap: (ctx) async {
            Navigator.pop(ctx);
            try {
              await svc.restoreSms(sdk > 0 && sdk < 29 ? 'change' : 'app');
            } catch (_) {}
          },
        ),
    ],
  );
}
