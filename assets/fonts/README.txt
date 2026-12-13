تفعيل خط IBM Plex Sans Arabic (اختياري — ترخيص OFL مجاني)
===========================================================
بدون هذه الخطوات يعمل التطبيق بخط النظام ولا يظهر أي خطأ.

1) نزّل العائلة من: https://fonts.google.com/specimen/IBM+Plex+Sans+Arabic
   (زر Get font / Download all). إن كان الإنترنت بطيئاً على الحاسوب فنزّلها من هاتفك وانقلها.
2) من مجلد static داخل الملف المضغوط خذ هذه الملفات الأربعة وضعها هنا (في assets/fonts/) بالأسماء نفسها تماماً:
     IBMPlexSansArabic-Regular.ttf
     IBMPlexSansArabic-Medium.ttf
     IBMPlexSansArabic-SemiBold.ttf
     IBMPlexSansArabic-Bold.ttf
3) افتح pubspec.yaml، وفي نهاية قسم flutter: أزل علامة # من بداية كل سطر في قسم fonts
   (من سطر "fonts:" حتى آخر ملف Bold) مع الحفاظ على المسافات البادئة، فيصير هكذا:

  fonts:
    - family: IBMPlexSansArabic
      fonts:
        - asset: assets/fonts/IBMPlexSansArabic-Regular.ttf
        - asset: assets/fonts/IBMPlexSansArabic-Medium.ttf
          weight: 500
        - asset: assets/fonts/IBMPlexSansArabic-SemiBold.ttf
          weight: 600
        - asset: assets/fonts/IBMPlexSansArabic-Bold.ttf
          weight: 700

4) نفّذ: flutter pub get
5) أوقف التطبيق بالكامل ثم flutter run (Hot Reload لا يكفي لتغيير الخطوط).

ملاحظات:
- اسم العائلة IBMPlexSansArabic مضبوط في lib/design/tokens.dart (AppText.family) ولا تغيّره.
- لو نقص أي ملف مذكور في pubspec يفشل البناء برسالة "unable to locate asset". إما أضف الملف أو احذف سطره من pubspec.
- لا يوجد ملف Bold؟ احذف سطري Bold (asset وweight) فقط؛ يستعمل Flutter أقرب وزن متاح.
- للتراجع: أعد علامة # أمام أسطر fonts.
