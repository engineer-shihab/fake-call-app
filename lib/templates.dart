import 'dart:convert';

import 'package:flutter/material.dart';

import 'services/storage_service.dart';
import 'theme.dart';

/// خيارات التكرار المشتركة بين تبويبي المكالمة والرسالة.
const Map<String, int> kRepeatOptions = {
  'بدون تكرار': 0,
  'يومياً': 1,
  'أسبوعياً': 7,
};

String repeatLabel(int days) => kRepeatOptions.entries
    .firstWhere((e) => e.value == days,
        orElse: () => const MapEntry('بدون تكرار', 0))
    .key;

/// قالب محفوظ لمكالمة أو رسالة للاستخدام السريع.
class FakeTemplate {
  final String title;
  final String name;
  final String number;
  final String message; // للرسائل
  final String device; // للمكالمات
  final String delay; // للمكالمات (نص التأخير المعروض)

  const FakeTemplate({
    required this.title,
    this.name = '',
    this.number = '',
    this.message = '',
    this.device = '',
    this.delay = '',
  });

  Map<String, dynamic> toMap() => {
        'title': title,
        'name': name,
        'number': number,
        'message': message,
        'device': device,
        'delay': delay,
      };

  factory FakeTemplate.fromMap(Map<String, dynamic> m) => FakeTemplate(
        title: (m['title'] ?? '') as String,
        name: (m['name'] ?? '') as String,
        number: (m['number'] ?? '') as String,
        message: (m['message'] ?? '') as String,
        device: (m['device'] ?? '') as String,
        delay: (m['delay'] ?? '') as String,
      );
}

/// تخزين القوالب (مفتاح مستقل لكل نوع: call / sms).
class TemplateStore {
  static String _key(String kind) => 'templates_$kind';

  static Future<List<FakeTemplate>> load(String kind) async {
    final raw = await StorageService.instance.getString(_key(kind));
    if (raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => FakeTemplate.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _save(String kind, List<FakeTemplate> list) =>
      StorageService.instance
          .setString(_key(kind), jsonEncode(list.map((e) => e.toMap()).toList()));

  /// يحفظ القالب في أول القائمة. نفس الاسم = استبدال.
  /// يُرجع true إذا استبدل قالباً موجوداً (للتمييز بين «حفظ» و«تحديث»).
  static Future<bool> add(String kind, FakeTemplate t) async {
    final list = await load(kind);
    final before = list.length;
    list.removeWhere((e) => e.title == t.title);
    final replaced = list.length != before;
    list.insert(0, t);
    await _save(kind, list);
    return replaced;
  }

  static Future<void> removeAt(String kind, int index) async {
    final list = await load(kind);
    if (index < 0 || index >= list.length) return;
    list.removeAt(index);
    await _save(kind, list);
  }
}

/// شريط القوالب أعلى تبويبي المكالمة والرسالة.
///  • القوالب المحفوظة تظهر كأزرار أفقية: لمسة واحدة = تعبئة الحقول.
///  • «حفظ الحالي» يحفظ ما في الشاشة باسم مقترح تلقائياً.
///  • «إدارة» تفتح قائمة فيها تطبيق وحذف (مع تأكيد).
class TemplatesBar extends StatefulWidget {
  /// 'call' أو 'sms'
  final String kind;

  /// يبني قالباً من حقول الشاشة الحالية (يُستدعى لحظة الحفظ).
  final FakeTemplate Function(String title) current;

  /// الاسم المقترح للقالب الجديد (يُستدعى لحظة الحفظ).
  final String Function() suggestTitle;

  /// هل في الشاشة بيانات تستحق الحفظ؟ (اسم أو رقم)
  final bool Function() hasContent;

  /// يملأ حقول الشاشة من القالب.
  final void Function(FakeTemplate t) onApply;

  const TemplatesBar({
    super.key,
    required this.kind,
    required this.current,
    required this.suggestTitle,
    required this.hasContent,
    required this.onApply,
  });

  @override
  State<TemplatesBar> createState() => _TemplatesBarState();
}

class _TemplatesBarState extends State<TemplatesBar> {
  List<FakeTemplate> _list = const [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final l = await TemplateStore.load(widget.kind);
    if (mounted) setState(() => _list = l);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  void _apply(FakeTemplate t) {
    widget.onApply(t);
    _toast('تم تطبيق «${t.title}»');
  }

  String _sub(FakeTemplate t) => widget.kind == 'sms'
      ? (t.message.isEmpty ? t.number : '${t.number}  ·  ${t.message}')
      : t.number;

  /// اسم افتراضي لا يطابق قالباً موجوداً بالخطأ.
  String _defaultTitle() {
    final s = widget.suggestTitle().trim();
    if (s.isNotEmpty) return s;
    return 'قالب ${_list.length + 1}';
  }

  Future<void> _save() async {
    if (!widget.hasContent()) {
      _toast('اكتب الاسم أو الرقم أولاً ثم احفظه كقالب');
      return;
    }
    final c = TextEditingController(text: _defaultTitle());
    c.selection = TextSelection(baseOffset: 0, extentOffset: c.text.length);
    final title = await showAppDialog<String>(
      context: context,
      icon: Icons.bookmark_add_rounded,
      title: 'حفظ كقالب',
      message: 'اختر اسماً تتعرّف به على القالب. الاسم نفسه يستبدل القالب القديم.',
      content: AppInputField(controller: c, hint: 'مثال: مكالمة من المدير'),
      actions: [
        const AppDialogAction(
            label: 'إلغاء', kind: AppDialogActionKind.quiet),
        AppDialogAction(
          label: 'حفظ',
          kind: AppDialogActionKind.primary,
          onTap: (ctx) => Navigator.pop(ctx, c.text),
        ),
      ],
    );
    // لا نُتلف الـ controller فوراً: الحوار ما زال يلعب حركة الإغلاق.
    Future<void>.delayed(const Duration(milliseconds: 600), c.dispose);
    if (title == null || title.trim().isEmpty || !mounted) return;
    final replaced =
        await TemplateStore.add(widget.kind, widget.current(title.trim()));
    await _reload();
    _toast(replaced ? 'تم تحديث القالب' : 'تم حفظ القالب');
  }

  Future<void> _manage() async {
    final picked = await showModalBottomSheet<FakeTemplate>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _ManageSheet(
        kind: widget.kind,
        sub: _sub,
        onChanged: _reload,
      ),
    );
    if (picked != null) _apply(picked);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final empty = _list.isEmpty;
    return Panel(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.bookmarks_rounded, size: 20, color: AppColors.gold),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text('القوالب', style: AppText.bodyStrong),
              ),
              if (!empty) ...[
                _MiniAction(
                  icon: Icons.tune_rounded,
                  label: 'إدارة',
                  onTap: _manage,
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              _MiniAction(
                icon: Icons.bookmark_add_rounded,
                label: 'حفظ الحالي',
                onTap: _save,
                filled: true,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (empty)
            Text(
              widget.kind == 'sms'
                  ? 'احفظ المرسل والرقم والنص كقالب، ثم استخدمه لاحقاً بلمسة واحدة.'
                  : 'احفظ الاسم والرقم والجهاز كقالب، ثم استخدمه لاحقاً بلمسة واحدة.',
              style: AppText.caption,
            )
          else
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _list.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(width: AppSpacing.sm),
                itemBuilder: (_, i) => _TplChip(
                  title: _list[i].title,
                  onTap: () => _apply(_list[i]),
                  onLongPress: _manage,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// زر صغير نصي بأيقونة (حفظ الحالي / إدارة).
class _MiniAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  const _MiniAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = AppColors.goldLight;
    return Material(
      color: filled ? AppColors.goldWashSoft : Colors.transparent,
      shape: StadiumBorder(
        side: BorderSide(
            color: filled ? AppColors.goldBorder : AppColors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 6),
              Text(label, style: AppText.caption.copyWith(color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

/// زر قالب محفوظ: لمسة = تطبيق، ضغطة مطوّلة = إدارة.
class _TplChip extends StatelessWidget {
  final String title;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _TplChip({
    required this.title,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface3,
      shape: StadiumBorder(side: BorderSide(color: AppColors.hairline)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 190, minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ورقة الإدارة: لمس صف = تطبيق القالب وإغلاق الورقة، أيقونة سلة = حذف بعد تأكيد.
class _ManageSheet extends StatefulWidget {
  final String kind;
  final String Function(FakeTemplate) sub;
  final Future<void> Function() onChanged;

  const _ManageSheet({
    required this.kind,
    required this.sub,
    required this.onChanged,
  });

  @override
  State<_ManageSheet> createState() => _ManageSheetState();
}

class _ManageSheetState extends State<_ManageSheet> {
  List<FakeTemplate> _list = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await TemplateStore.load(widget.kind);
    if (mounted) setState(() => _list = l);
  }

  Future<void> _delete(int i) async {
    final t = _list[i];
    final ok = await showAppDialog<bool>(
      context: context,
      icon: Icons.delete_outline_rounded,
      tone: AppDialogTone.danger,
      title: 'حذف القالب',
      message: 'سيُحذف القالب «${t.title}» نهائياً.',
      actions: [
        const AppDialogAction(
            label: 'إلغاء', kind: AppDialogActionKind.quiet),
        const AppDialogAction(
          label: 'حذف',
          kind: AppDialogActionKind.destructive,
          value: true,
        ),
      ],
    );
    if (ok != true) return;
    await TemplateStore.removeAt(widget.kind, i);
    await _load();
    await widget.onChanged();
    if (!mounted) return;
    if (_list.isEmpty) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.xs),
            child: Text('القوالب المحفوظة', style: AppText.title),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.sm),
            child: Text('المس قالباً لاستخدامه، أو السلة لحذفه.',
                style: AppText.caption),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              children: [
                for (int i = 0; i < _list.length; i++)
                  InkWell(
                    onTap: () => Navigator.pop(context, _list[i]),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 60),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xl, vertical: AppSpacing.sm),
                        child: Row(
                          children: [
                            const IconBadge(
                                icon: Icons.bookmark_rounded, size: 40),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_list[i].title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.body),
                                  if (widget.sub(_list[i]).isNotEmpty)
                                    Text(widget.sub(_list[i]),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppText.caption),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'حذف',
                              onPressed: () => _delete(i),
                              icon: Icon(Icons.delete_outline_rounded,
                                  color: AppColors.danger),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
