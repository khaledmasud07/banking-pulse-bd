import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/haptics.dart';
import '../../../../core/widgets/bouncing_tap.dart';
import '../../../../core/widgets/ios_modal_sheet.dart';
import '../../../circulars/models/circular_model.dart';
import '../../providers/search_provider.dart';

/// Opens the iOS-style Advanced Search Filter bottom sheet.
Future<SearchFilters?> showSearchFilterSheet(
  BuildContext context, {
  required SearchFilters initialFilters,
}) {
  AppHaptics.light();
  return showIosModalSheet<SearchFilters>(
    context: context,
    builder: (_) => _SearchFilterSheetBody(initialFilters: initialFilters),
  );
}

class _SearchFilterSheetBody extends StatefulWidget {
  const _SearchFilterSheetBody({required this.initialFilters});

  final SearchFilters initialFilters;

  @override
  State<_SearchFilterSheetBody> createState() => _SearchFilterSheetBodyState();
}

class _SearchFilterSheetBodyState extends State<_SearchFilterSheetBody> {
  late SearchFilters _draft;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialFilters;
  }

  void _toggleDepartment(BbDepartment dept) {
    AppHaptics.light();
    final next = Set<BbDepartment>.from(_draft.departments);
    if (!next.add(dept)) {
      next.remove(dept);
    }
    setState(() => _draft = _draft.copyWith(departments: next));
  }

  Future<void> _selectDatePreset(SearchDatePreset preset) async {
    AppHaptics.light();
    if (preset == SearchDatePreset.custom) {
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2022, 1, 1),
        lastDate: DateTime(2027, 12, 31),
        initialDateRange: _draft.customDateRange ??
            DateTimeRange(
              start: DateTime(2026, 11, 1),
              end: DateTime(2026, 12, 24),
            ),
      );
      if (range != null && mounted) {
        setState(
          () => _draft = _draft.copyWith(
            datePreset: SearchDatePreset.custom,
            customDateRange: range,
          ),
        );
      }
      return;
    }

    setState(
      () => _draft = _draft.copyWith(
        datePreset: preset,
        clearCustomDateRange: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomPadding + 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Sheet Header
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Advanced Filters',
                      style: AppTextStyles.title2(brightness),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Narrow results by department, timeframe, and status.',
                      style: AppTextStyles.caption(brightness).copyWith(
                        fontSize: 12,
                        color: AppColors.textSecondary(brightness),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () {
                  AppHaptics.selection();
                  setState(() => _draft = const SearchFilters());
                },
                child: Text(
                  'Reset',
                  style: AppTextStyles.subheadline(brightness).copyWith(
                    color: accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Multi-select Departments
          Text(
            'DEPARTMENTS (MULTI-SELECT)',
            style: AppTextStyles.categoryTag(brightness),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: BbDepartment.values.map((dept) {
              final selected = _draft.departments.contains(dept);
              final deptColor = dept.colorFor(brightness);
              return BouncingTap(
                onTap: () => _toggleDepartment(dept),
                borderRadius: BorderRadius.circular(999),
                enableHaptic: false,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? deptColor
                        : AppColors.secondaryCard(brightness),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected
                          ? deptColor
                          : AppColors.border(brightness),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    dept.code,
                    style: AppTextStyles.subheadline(brightness).copyWith(
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? Colors.white
                          : AppColors.textPrimary(brightness),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 22),

          // Date Range
          Text(
            'DATE RANGE',
            style: AppTextStyles.categoryTag(brightness),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: SearchDatePreset.values.map((preset) {
              final selected = _draft.datePreset == preset;
              final label = preset == SearchDatePreset.custom &&
                      _draft.customDateRange != null
                  ? '${formatShortDate(_draft.customDateRange!.start)} – ${formatShortDate(_draft.customDateRange!.end)}'
                  : preset.label;
              return BouncingTap(
                onTap: () => _selectDatePreset(preset),
                borderRadius: BorderRadius.circular(999),
                enableHaptic: false,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? accent.withValues(alpha: isDark ? 0.28 : 0.14)
                        : AppColors.secondaryCard(brightness),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected
                          ? accent
                          : AppColors.border(brightness),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    label,
                    style: AppTextStyles.subheadline(brightness).copyWith(
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? accent
                          : AppColors.textPrimary(brightness),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 22),

          // Status Toggles
          Text(
            'STATUS',
            style: AppTextStyles.categoryTag(brightness),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: AppColors.secondaryCard(brightness),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.border(brightness),
                width: 1,
              ),
            ),
            child: Column(
              children: [
                _SwitchRow(
                  title: 'Active Only',
                  subtitle: 'Exclude superseded policy circulars',
                  value: _draft.activeOnly,
                  onChanged: (v) {
                    AppHaptics.light();
                    setState(() => _draft = _draft.copyWith(activeOnly: v));
                  },
                ),
                Divider(height: 1, indent: 16, color: AppColors.border(brightness)),
                _SwitchRow(
                  title: 'Has Deadline',
                  subtitle: 'Only circulars with compliance due dates',
                  value: _draft.hasDeadline,
                  onChanged: (v) {
                    AppHaptics.light();
                    setState(() => _draft = _draft.copyWith(hasDeadline: v));
                  },
                ),
                Divider(height: 1, indent: 16, color: AppColors.border(brightness)),
                _SwitchRow(
                  title: 'Amended',
                  subtitle: 'Amended or supersedes previous circulars',
                  value: _draft.amendedOnly,
                  onChanged: (v) {
                    AppHaptics.light();
                    setState(() => _draft = _draft.copyWith(amendedOnly: v));
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Apply CTA
          SizedBox(
            width: double.infinity,
            child: CupertinoButton(
              color: accent,
              borderRadius: BorderRadius.circular(16),
              padding: const EdgeInsets.symmetric(vertical: 14),
              onPressed: () {
                AppHaptics.light();
                Navigator.of(context).pop(_draft);
              },
              child: Text(
                _draft.hasAny
                    ? 'Apply Filters (${_draft.activeFilterCount})'
                    : 'Show All Results',
                style: AppTextStyles.headline(brightness).copyWith(
                  color: Colors.white,
                  fontSize: 15.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.headline(brightness)
                      .copyWith(fontSize: 14.5),
                ),
                Text(subtitle, style: AppTextStyles.caption(brightness)),
              ],
            ),
          ),
          CupertinoSwitch(
            value: value,
            activeTrackColor: AppColors.brandEmerald(brightness),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
