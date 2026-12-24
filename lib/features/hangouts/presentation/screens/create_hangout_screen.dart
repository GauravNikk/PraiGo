import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/campus_presets.dart';
import '../../../../core/errors/hangout_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../domain/entities/hangout.dart';
import '../../domain/rules/hangout_rules.dart';
import '../providers/hangout_providers.dart';
import '../providers/hangouts_controller.dart';

class CreateHangoutScreen extends ConsumerStatefulWidget {
  const CreateHangoutScreen({super.key, this.template});
  final Hangout? template;

  @override
  ConsumerState<CreateHangoutScreen> createState() =>
      _CreateHangoutScreenState();
}

class _CreateHangoutScreenState extends ConsumerState<CreateHangoutScreen> {
  static const _uuid = Uuid();

  final _titleCtrl = TextEditingController();
  final _placeCtrl = TextEditingController();
  final _planCtrl = TextEditingController();
  final _feeCtrl = TextEditingController();
  final _planFeeCtrl = TextEditingController();

  String _categoryId = CampusPresets.categories.first.id;
  Duration? _offset = const Duration(minutes: 30);
  DateTime? _customTime;
  Duration _duration = AppConstants.defaultHangoutDuration;
  int _maxPeople = AppConstants.defaultMaxPeople;
  bool _isPaid = false;
  bool _newPlanIsPaid = false;
  String _newPlanType = 'chai';
  final List<HangoutPlanItem> _plans = [];
  bool _saving = false;

  String? _titleErr;
  String? _placeErr;
  String? _timeErr;

  @override
  void initState() {
    super.initState();
    final t = widget.template;
    if (t != null) {
      _titleCtrl.text = t.title;
      _placeCtrl.text = t.place;
      _categoryId = t.category;
      _maxPeople = t.maxPeople;
      _duration = t.duration;
      _isPaid = t.isPaid;
      if (t.isPaid && t.feeAmount > 0) {
        _feeCtrl.text = t.feeAmount.toString();
      }
      _plans.addAll(
        t.plans.map(
          (p) => HangoutPlanItem(
            id: _uuid.v4(),
            title: p.title,
            type: p.type,
            isPaid: p.isPaid,
            feeAmount: p.feeAmount,
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _placeCtrl.dispose();
    _planCtrl.dispose();
    _feeCtrl.dispose();
    _planFeeCtrl.dispose();
    super.dispose();
  }

  DateTime _startTime(DateTime now) =>
      _customTime ?? now.add(_offset ?? const Duration(minutes: 30));

  Future<void> _pickTime() async {
    final now = ref.read(clockProvider)();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_startTime(now)),
    );
    if (picked == null || !mounted) return;

    var chosen = DateTime(
      now.year,
      now.month,
      now.day,
      picked.hour,
      picked.minute,
    );
    if (chosen.isBefore(now.add(AppConstants.minLeadTime))) {
      chosen = chosen.add(const Duration(days: 1));
    }

    setState(() {
      _offset = null;
      _customTime = chosen;
      _timeErr = null;
    });
  }

  void _addPlan({String? title, String? type}) {
    final text = (title ?? _planCtrl.text).trim();
    if (text.isEmpty) return;
    final parsedFee = _newPlanIsPaid
        ? (int.tryParse(_planFeeCtrl.text.trim()) ?? 0)
        : 0;
    HapticFeedback.selectionClick();
    setState(() {
      _plans.add(
        HangoutPlanItem(
          id: _uuid.v4(),
          title: text,
          type: type ?? _newPlanType,
          isPaid: _newPlanIsPaid && parsedFee > 0,
          feeAmount: _newPlanIsPaid && parsedFee > 0 ? parsedFee : 0,
        ),
      );
      if (title == null) _planCtrl.clear();
      _planFeeCtrl.clear();
      _newPlanIsPaid = false;
    });
  }

  bool _validate(DateTime now) {
    final start = _startTime(now);
    final checkTitle = HangoutRules.validateCreateInput(
      title: _titleCtrl.text,
      place: 'ok',
      startTime: start,
      maxPeople: _maxPeople,
      now: now,
    );
    final checkPlace = HangoutRules.validateCreateInput(
      title: 'Valid title',
      place: _placeCtrl.text,
      startTime: start,
      maxPeople: _maxPeople,
      now: now,
    );
    final checkTime = HangoutRules.validateCreateInput(
      title: 'Valid title',
      place: 'Valid place',
      startTime: start,
      maxPeople: _maxPeople,
      now: now,
    );

    final tErr = checkTitle.failureOrNull?.field == 'title'
        ? checkTitle.failureOrNull!.message
        : null;
    final pErr = checkPlace.failureOrNull?.field == 'place'
        ? checkPlace.failureOrNull!.message
        : null;
    final tmErr = checkTime.failureOrNull?.field == 'startTime'
        ? checkTime.failureOrNull!.message
        : null;

    setState(() {
      _titleErr = tErr;
      _placeErr = pErr;
      _timeErr = tmErr;
    });
    return tErr == null && pErr == null && tmErr == null;
  }

  Future<void> _submit() async {
    if (_saving) return;
    final now = ref.read(clockProvider)();
    if (!_validate(now)) return;

    setState(() => _saving = true);
    final parsedFee = _isPaid ? (int.tryParse(_feeCtrl.text.trim()) ?? 0) : 0;
    final res = await ref
        .read(hangoutsControllerProvider.notifier)
        .createHangout(
          title: _titleCtrl.text,
          place: _placeCtrl.text,
          startTime: _startTime(now),
          maxPeople: _maxPeople,
          category: _categoryId,
          duration: _duration,
          plans: _plans,
          isPaid: _isPaid && parsedFee > 0,
          feeAmount: _isPaid && parsedFee > 0 ? parsedFee : 0,
        );

    if (!mounted) return;
    setState(() => _saving = false);

    switch (res) {
      case Success<Hangout, HangoutFailure>(:final value):
        await HapticFeedback.mediumImpact();
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Hangout live! Spots open: ${value.spotsLeft}'),
            ),
          );
        context.pop();
      case Failure<Hangout, HangoutFailure>(:final failure):
        if (failure is ValidationFailure) {
          setState(() {
            if (failure.field == 'title') _titleErr = failure.message;
            if (failure.field == 'place') _placeErr = failure.message;
            if (failure.field == 'startTime') _timeErr = failure.message;
          });
        } else {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(failure.message)));
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final now = ref.watch(clockProvider)();
    final spotsOpen = _maxPeople - 1;
    final isRepeat = widget.template != null;

    return Scaffold(
      backgroundColor: c.bgCanvas,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Close',
          onPressed: () => context.pop(),
        ),
        title: Text(
          isRepeat ? 'Run it again' : 'Start a hangout',
          style: AppTypography.cardTitle(c, fontSize: 18),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppConstants.maxContentWidth,
            ),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                Text(
                  isRepeat
                      ? 'Details copied from the last hangout — pick a fresh time and go live.'
                      : 'Keep it quick — campus plans happen in the next few hours.',
                  style: AppTypography.body(c),
                ),
                const SizedBox(height: 20),
                Text(
                  'What are we doing?',
                  style: AppTypography.label(c, fontSize: 14),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _titleCtrl,
                  textInputAction: TextInputAction.next,
                  maxLength: AppConstants.maxTitleLength,
                  onChanged: (_) {
                    if (_titleErr != null) setState(() => _titleErr = null);
                  },
                  decoration: InputDecoration(
                    hintText: 'e.g., Chai at Nescafe',
                    errorText: _titleErr,
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 18),
                Text('Vibe', style: AppTypography.label(c, fontSize: 14)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in CampusPresets.categories)
                      _categoryPill(
                        c,
                        preset,
                        _categoryId == preset.id,
                        () => setState(() => _categoryId = preset.id),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Where on campus?',
                  style: AppTypography.label(c, fontSize: 14),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _placeCtrl,
                  textInputAction: TextInputAction.done,
                  maxLength: AppConstants.maxPlaceLength,
                  onChanged: (_) {
                    if (_placeErr != null) setState(() => _placeErr = null);
                  },
                  decoration: InputDecoration(
                    hintText: 'e.g., Library Lawns',
                    errorText: _placeErr,
                    prefixIcon: Icon(
                      Icons.place_outlined,
                      color: c.textSecondary,
                      size: 20,
                    ),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final spot in CampusPresets.locations)
                      InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _placeCtrl.text = spot;
                          setState(() => _placeErr = null);
                        },
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: c.bgSurfaceAlt,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            spot,
                            style: AppTypography.body(c, fontSize: 12.5)
                                .copyWith(color: c.textPrimary),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Text('When?', style: AppTypography.label(c, fontSize: 14)),
                    const Spacer(),
                    Text(
                      TimeFormatter.exactLabel(_startTime(now), now),
                      style: AppTypography.mono(c.accentPrimary, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in CampusPresets.startTimes)
                      _pill(
                        c,
                        preset.label,
                        _customTime == null && _offset == preset.offset,
                        () => setState(() {
                          _customTime = null;
                          _offset = preset.offset;
                          _timeErr = null;
                        }),
                      ),
                    _pill(
                      c,
                      _customTime == null
                          ? 'Custom'
                          : TimeFormatter.shortTime(_customTime!),
                      _customTime != null,
                      _pickTime,
                    ),
                  ],
                ),
                if (_timeErr != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _timeErr!,
                    style: AppTypography.body(c, fontSize: 12.5)
                        .copyWith(color: c.statusError),
                  ),
                ],
                const SizedBox(height: 18),
                Text(
                  'How long? (auto-ends after)',
                  style: AppTypography.label(c, fontSize: 14),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final d in AppConstants.durationOptions)
                      _pill(
                        c,
                        d.inMinutes >= 60
                            ? '${d.inMinutes / 60 == d.inMinutes ~/ 60 ? '${d.inMinutes ~/ 60}' : (d.inMinutes / 60).toStringAsFixed(1)}h'
                            : '${d.inMinutes}m',
                        _duration == d,
                        () => setState(() => _duration = d),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Hangout entry fee',
                  style: AppTypography.label(c, fontSize: 14),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _pill(
                      c,
                      'Free',
                      !_isPaid,
                      () => setState(() => _isPaid = false),
                    ),
                    const SizedBox(width: 8),
                    _pill(
                      c,
                      'Paid',
                      _isPaid,
                      () => setState(() => _isPaid = true),
                    ),
                    if (_isPaid) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _feeCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            prefixText: '₹ ',
                            hintText: 'Amount',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 20),

                // Plans / activities builder
                Text(
                  'Plans inside this hangout (optional)',
                  style: AppTypography.label(c, fontSize: 14),
                ),
                const SizedBox(height: 4),
                Text(
                  'Add chai, games, or discussion topics people can join in on.',
                  style: AppTypography.body(c, fontSize: 12.5),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _planCtrl,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _addPlan(),
                        decoration: const InputDecoration(
                          hintText: 'e.g., Play Codenames',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 50,
                      child: FilledButton(
                        onPressed: _addPlan,
                        style: FilledButton.styleFrom(
                          backgroundColor: c.textPrimary,
                          foregroundColor: c.bgCanvas,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Icon(Icons.add_rounded),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final t in CampusPresets.planTypeOptions) ...[
                        ChoiceChip(
                          selected: _newPlanType == t.id,
                          onSelected: (_) =>
                              setState(() => _newPlanType = t.id),
                          avatar: Icon(t.icon, size: 15),
                          label: Text(
                            t.label,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    ChoiceChip(
                      selected: !_newPlanIsPaid,
                      onSelected: (_) =>
                          setState(() => _newPlanIsPaid = false),
                      label: const Text('Free', style: TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      selected: _newPlanIsPaid,
                      onSelected: (_) => setState(() => _newPlanIsPaid = true),
                      label: const Text('Paid', style: TextStyle(fontSize: 12)),
                    ),
                    if (_newPlanIsPaid) ...[
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 110,
                        child: TextField(
                          controller: _planFeeCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            isDense: true,
                            prefixText: '₹ ',
                            hintText: '50',
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tpl in CampusPresets.quickPlanTemplates)
                      ActionChip(
                        avatar: Icon(CampusPresets.planIcon(tpl.type), size: 14),
                        label: Text(
                          tpl.title,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onPressed: () =>
                            _addPlan(title: tpl.title, type: tpl.type),
                      ),
                  ],
                ),
                if (_plans.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  for (var i = 0; i < _plans.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: c.bgSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            CampusPresets.planIcon(_plans[i].type),
                            size: 18,
                            color: c.accentPrimary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _plans[i].title,
                              style: AppTypography.label(c, fontSize: 13.5),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: _plans[i].isPaid
                                  ? c.statusLow.withValues(alpha: 0.14)
                                  : c.statusOpen.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _plans[i].feeLabel,
                              style: AppTypography.mono(
                                _plans[i].isPaid ? c.statusLow : c.statusOpen,
                                fontSize: 10.5,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () => setState(() => _plans.removeAt(i)),
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.bgSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: c.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Max people',
                              style: AppTypography.cardTitle(c, fontSize: 16),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'You join as host/admin — $spotsOpen '
                              '${spotsOpen == 1 ? 'spot' : 'spots'} left.',
                              style: AppTypography.body(c, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      _stepperBtn(
                        c,
                        Icons.remove_rounded,
                        'Decrease max people',
                        _maxPeople > AppConstants.minPeople
                            ? () => setState(() => _maxPeople--)
                            : null,
                      ),
                      SizedBox(
                        width: 42,
                        child: Text(
                          '$_maxPeople',
                          textAlign: TextAlign.center,
                          style: AppTypography.mono(
                            c.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      _stepperBtn(
                        c,
                        Icons.add_rounded,
                        'Increase max people',
                        _maxPeople < AppConstants.maxPeople
                            ? () => setState(() => _maxPeople++)
                            : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                SizedBox(
                  height: 54,
                  child: FilledButton(
                    onPressed: _saving ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: c.accentPrimary,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: c.bgSurfaceAlt,
                      disabledForegroundColor: c.statusFull,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            'Go live',
                            style: AppTypography.label(c, fontSize: 15.5)
                                .copyWith(color: Colors.white),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _categoryPill(
    AppColors c,
    HangoutCategoryPreset preset,
    bool selected,
    VoidCallback onTap,
  ) => InkWell(
    onTap: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    borderRadius: BorderRadius.circular(999),
    child: AnimatedContainer(
      duration: AppConstants.fastAnimation,
      constraints: const BoxConstraints(minHeight: AppConstants.minTouchTarget),
      padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
      decoration: BoxDecoration(
        color: selected ? c.textPrimary : c.bgSurface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: selected ? c.textPrimary : c.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: selected
                  ? preset.tint
                  : preset.tint.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              preset.icon,
              size: 16,
              color: selected ? Colors.white : preset.tint,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            preset.label,
            style: AppTypography.label(c, fontSize: 13).copyWith(
              color: selected ? c.bgCanvas : c.textPrimary,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _pill(AppColors c, String label, bool selected, VoidCallback onTap) =>
      InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: AppConstants.fastAnimation,
          constraints: const BoxConstraints(
            minHeight: AppConstants.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? c.textPrimary : c.bgSurface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? c.textPrimary : c.borderSubtle),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppTypography.label(c, fontSize: 13).copyWith(
                  color: selected ? c.bgCanvas : c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _stepperBtn(
    AppColors c,
    IconData icon,
    String tooltip,
    VoidCallback? onTap,
  ) => IconButton(
    onPressed: onTap == null
        ? null
        : () {
            HapticFeedback.selectionClick();
            onTap();
          },
    tooltip: tooltip,
    constraints: const BoxConstraints(
      minWidth: AppConstants.minTouchTarget,
      minHeight: AppConstants.minTouchTarget,
    ),
    style: IconButton.styleFrom(
      backgroundColor: c.bgSurfaceAlt,
      foregroundColor: c.textPrimary,
      disabledBackgroundColor: c.bgSurfaceAlt.withValues(alpha: 0.45),
      disabledForegroundColor: c.statusFull,
      shape: const CircleBorder(),
    ),
    icon: Icon(icon, size: 20),
  );
}
