import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/bouncing_tap.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/widgets/ios_toast.dart';

enum _HolidayKind { national, religious, bankHoliday }

enum _HolidayFilter {
  upcoming('Upcoming'),
  previous('Previous'),
  all('All'),
  national('National'),
  religious('Religious'),
  bankHoliday('Bank Holiday');

  const _HolidayFilter(this.label);

  final String label;
}

class _BankHolidayItem {
  const _BankHolidayItem({
    required this.date,
    required this.name,
    required this.category,
    required this.kind,
    required this.note,
    this.isMoonSighting = false,
  });

  final DateTime date;
  final String name;
  final String category;
  final _HolidayKind kind;
  final String note;
  final bool isMoonSighting;

  String get id => '${date.year}-${date.month}-${date.day}-$name';

  bool get isLongWeekend =>
      date.weekday == DateTime.sunday || date.weekday == DateTime.thursday;
}

/// Live, interactive Bangladesh Bank Holiday Calendar with countdown banner,
/// Long Weekend indicator, category filter chips, month jump strip, and
/// expandable cards with direct Share support.
class BankHolidayScreen extends StatefulWidget {
  const BankHolidayScreen({super.key});

  @override
  State<BankHolidayScreen> createState() => _BankHolidayScreenState();
}

class _BankHolidayScreenState extends State<BankHolidayScreen> {
  _HolidayFilter _filter = _HolidayFilter.upcoming;
  String? _expandedId;
  int? _selectedMonth;
  final Map<int, GlobalKey> _monthKeys = {};

  static final List<_BankHolidayItem> _holidays = [
    // 2026 Official BB Holidays (DOS Circular Letter No-20, 16 Nov 2025 — 28 Days)
    _BankHolidayItem(
      date: DateTime(2026, 2, 4),
      name: 'Shab-e-Barat',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note:
          'Scheduled banks remain closed across Bangladesh per DOS Circular Letter No-20.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 2, 21),
      name: 'Shahid Day & Int\'l Mother Language Day',
      category: 'National Holiday',
      kind: _HolidayKind.national,
      note:
          'Public & scheduled bank closure honoring Language Movement martyrs.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 3, 17),
      name: 'Shab-e-Qadr',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Branch banking & clearing houses remain closed nationwide.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 3, 19),
      name: 'Eid-ul-Fitr & Jumat-ul-Wida (Day 1)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: '5-day Eid-ul-Fitr bank closure (19–23 March 2026) per DOS Circular No-20.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 3, 20),
      name: 'Eid-ul-Fitr & Jumat-ul-Wida (Day 2)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Eid-ul-Fitr banking closure; ADC/ATM & MFS networks stay active 24/7.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 3, 21),
      name: 'Eid-ul-Fitr (Eid Day)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Primary Eid-ul-Fitr holiday; special industrial area branches notified separately.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 3, 22),
      name: 'Eid-ul-Fitr Holiday (Day 4)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Eid-ul-Fitr scheduled bank closure.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 3, 23),
      name: 'Eid-ul-Fitr Holiday (Day 5)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Final day of 5-day Eid-ul-Fitr closure; BEFTN & RTGS resume next working day.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 3, 26),
      name: 'Independence & National Day',
      category: 'National Holiday',
      kind: _HolidayKind.national,
      note: 'National public holiday; all scheduled banks and BB offices closed.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 4, 13),
      name: 'Chaitra Sankranti (Hill Districts)',
      category: 'Regional Holiday',
      kind: _HolidayKind.national,
      note: 'Applicable only for Rangamati, Khagrachari & Bandarban Hill Districts.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 4, 14),
      name: 'Bengali New Year\'s Day (Pahela Baishakh)',
      category: 'National Holiday',
      kind: _HolidayKind.national,
      note: 'Bangla Noboborsho public holiday across all bank branches.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 5, 1),
      name: 'May Day & Buddha Purnima',
      category: 'National & Religious Holiday',
      kind: _HolidayKind.national,
      isMoonSighting: true,
      note: 'International Workers\' Day & Boishakhi Purnima closure.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 5, 26),
      name: 'Eid-ul-Azha Holiday (Day 1)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: '6-day Eid-ul-Azha closure (26–31 May 2026) per DOS Circular No-20.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 5, 27),
      name: 'Eid-ul-Azha Holiday (Day 2)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Eid-ul-Azha holiday; cattle-market & garment-belt branches subject to DOS circular.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 5, 28),
      name: 'Eid-ul-Azha (Eid Day)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Primary Eid-ul-Azha public & scheduled bank closure.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 5, 29),
      name: 'Eid-ul-Azha Holiday (Day 4)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Scheduled bank closure during Eid-ul-Azha.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 5, 30),
      name: 'Eid-ul-Azha Holiday (Day 5)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Scheduled bank closure during Eid-ul-Azha.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 5, 31),
      name: 'Eid-ul-Azha Holiday (Day 6)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Final day of 6-day Eid-ul-Azha holiday; Treasury & AD desks resume next banking day.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 6, 26),
      name: 'Ashura',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: '10th Muharram bank closure per Bangladesh Bank DOS schedule.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 7, 1),
      name: 'Bank Holiday (Half-Yearly Closing)',
      category: 'Scheduled Bank Closure',
      kind: _HolidayKind.bankHoliday,
      note: 'Branches closed to public for half-yearly financial reconciliation; internal closing ops continue.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 8, 5),
      name: 'July Mass Uprising Day',
      category: 'National Holiday',
      kind: _HolidayKind.national,
      note: 'Gazetted national public & bank holiday.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 8, 26),
      name: 'Eid-e-Milad-un-Nabi (S)',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Scheduled bank & RTGS/BACPS settlement closure.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 9, 4),
      name: 'Janmashtami',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      note: 'Public & scheduled bank holiday across Bangladesh.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 10, 20),
      name: 'Durga Puja (Nabami)',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      note: 'Day 1 of 2-day Durga Puja scheduled bank holiday.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 10, 21),
      name: 'Durga Puja (Bijoya Dashami)',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      note: 'Public holiday; all scheduled banks and BB clearing houses closed.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 12, 16),
      name: 'Victory Day',
      category: 'National Holiday',
      kind: _HolidayKind.national,
      note: 'National public holiday commemorating Victory Day.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 12, 25),
      name: 'Christmas Day',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      note: 'Public & scheduled bank closure nationwide.',
    ),
    _BankHolidayItem(
      date: DateTime(2026, 12, 31),
      name: 'Bank Holiday (Annual Closing)',
      category: 'Scheduled Bank Closure',
      kind: _HolidayKind.bankHoliday,
      note: 'Customer transactions suspended for annual accounts closing & regulatory balance verification.',
    ),

    // 2027 Official BB Holidays (SDAD Circular Letter No-25, 29 Nov 2026 — 31 Days)
    _BankHolidayItem(
      date: DateTime(2027, 1, 24),
      name: 'Shab-e-Barat',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Sunday scheduled bank closure per BB SDAD Circular Letter No-25.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 2, 21),
      name: 'Shahid Day & Int\'l Mother Language Day',
      category: 'National Holiday',
      kind: _HolidayKind.national,
      note: 'Sunday holiday creating a 3-day Fri–Sun Long Weekend for bank staff.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 3, 5),
      name: 'Jumat-ul-Wida',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      note: 'Last Friday of Ramadan scheduled holiday per SDAD Circular No-25.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 3, 7),
      name: 'Shab-e-Qadr',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Sunday holiday; forms a Fri–Sun break with weekend.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 3, 8),
      name: 'Eid-ul-Fitr Holiday (Day 1)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: '5-day Eid-ul-Fitr schedule (8–12 March 2027, Mon–Fri).',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 3, 9),
      name: 'Eid-ul-Fitr Holiday (Day 2)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Day before Eid-ul-Fitr; ATM/MFS networks remain operational.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 3, 10),
      name: 'Eid-ul-Fitr (Eid Day)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Primary Eid-ul-Fitr holiday subject to moon sighting.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 3, 11),
      name: 'Eid-ul-Fitr Holiday (Day 4)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Post-Eid scheduled bank closure.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 3, 12),
      name: 'Eid-ul-Fitr Holiday (Day 5)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Final day of 5-day Eid-ul-Fitr closure.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 3, 26),
      name: 'Independence & National Day',
      category: 'National Holiday',
      kind: _HolidayKind.national,
      note: 'National public & scheduled bank holiday.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 4, 13),
      name: 'Chaitra Sankranti (Hill Districts)',
      category: 'Regional Holiday',
      kind: _HolidayKind.national,
      note: 'Applicable only for Rangamati, Khagrachari & Bandarban Hill Districts.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 4, 14),
      name: 'Bengali New Year\'s Day (Pahela Baishakh)',
      category: 'National Holiday',
      kind: _HolidayKind.national,
      note: 'Bangla New Year holiday across all bank offices.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 5, 1),
      name: 'May Day',
      category: 'National Holiday',
      kind: _HolidayKind.national,
      note: 'International Workers\' Day public & bank closure.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 5, 15),
      name: 'Eid-ul-Azha Holiday (Day 1)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: '6-day Eid-ul-Azha closure (15–20 May 2027) per SDAD Circular No-25.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 5, 16),
      name: 'Eid-ul-Azha Holiday (Day 2)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Sunday Eid-ul-Azha scheduled bank closure.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 5, 17),
      name: 'Eid-ul-Azha (Eid Day)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Primary Eid-ul-Azha closure subject to moon sighting.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 5, 18),
      name: 'Eid-ul-Azha Holiday (Day 4)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Post-Eid scheduled bank closure.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 5, 19),
      name: 'Eid-ul-Azha Holiday (Day 5)',
      category: 'Eid Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Post-Eid scheduled bank closure.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 5, 20),
      name: 'Eid-ul-Azha Holiday & Buddha Purnima',
      category: 'Eid & Religious Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Day 6 of Eid-ul-Azha and Boishakhi Purnima coincide on 20 May 2027.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 6, 16),
      name: 'Ashura',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: '10th Muharram scheduled bank closure subject to moon sighting.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 7, 1),
      name: 'Bank Holiday (Half-Yearly Closing)',
      category: 'Scheduled Bank Closure',
      kind: _HolidayKind.bankHoliday,
      note: 'Branches closed to public for half-yearly closing; Thu–Sat Long Weekend.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 8, 5),
      name: 'July Mass Uprising Day',
      category: 'National Holiday',
      kind: _HolidayKind.national,
      note: 'Thursday gazetted holiday forming a Thu–Sat Long Weekend.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 8, 15),
      name: 'Eid-e-Milad-un-Nabi (S)',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      isMoonSighting: true,
      note: 'Sunday scheduled bank closure subject to moon sighting.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 8, 25),
      name: 'Janmashtami',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      note: 'Public & scheduled bank holiday nationwide.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 10, 9),
      name: 'Durga Puja (Nabami)',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      note: 'Day 1 of 2-day Durga Puja scheduled bank holiday.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 10, 10),
      name: 'Durga Puja (Bijoya Dashami)',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      note: 'Sunday Durga Puja closure for all scheduled banks & clearing houses.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 11, 7),
      name: 'National Revolution and Solidarity Day',
      category: 'National Holiday',
      kind: _HolidayKind.national,
      note: 'Sunday national holiday per SDAD Circular Letter No-25.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 12, 16),
      name: 'Victory Day',
      category: 'National Holiday',
      kind: _HolidayKind.national,
      note: 'Thursday Victory Day holiday forming a 3-day Thu–Sat Long Weekend.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 12, 25),
      name: 'Christmas Day',
      category: 'Religious Holiday',
      kind: _HolidayKind.religious,
      note: 'Public & scheduled bank holiday.',
    ),
    _BankHolidayItem(
      date: DateTime(2027, 12, 31),
      name: 'Bank Holiday (Annual Closing)',
      category: 'Scheduled Bank Closure',
      kind: _HolidayKind.bankHoliday,
      note: 'Annual bank closing for statutory audit & balance sheet reconciliation.',
    ),
  ];

  static const List<String> _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> _shortMonths = [
    'JAN',
    'FEB',
    'MAR',
    'APR',
    'MAY',
    'JUN',
    'JUL',
    'AUG',
    'SEP',
    'OCT',
    'NOV',
    'DEC',
  ];

  static const List<String> _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  String _countdownLabel(DateTime target, DateTime today) {
    final diff = DateTime(target.year, target.month, target.day)
        .difference(DateTime(today.year, today.month, today.day))
        .inDays;
    if (diff <= 0) return 'Today';
    if (diff == 1) return 'Tomorrow';
    return 'In $diff days';
  }

  void _jumpToMonth(int month) {
    AppHaptics.light();
    setState(() => _selectedMonth = month);
    final ctx = _monthKeys[month]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
        alignment: 0.08,
      );
    }
  }

  Future<void> _shareHoliday(_BankHolidayItem item) async {
    AppHaptics.light();
    final wd = _weekdays[item.date.weekday - 1];
    final mName = _months[item.date.month - 1];
    final lw = item.isLongWeekend ? ' (Long Weekend!)' : '';
    final moon = item.isMoonSighting ? '\n*Subject to moon sighting.' : '';
    final text =
        'Bangladesh Bank Holiday: ${item.name}$lw\nDate: $wd, ${item.date.day} $mName ${item.date.year}\nCategory: ${item.category}$moon';
    try {
      await SharePlus.instance.share(
        ShareParams(text: text, subject: 'BB Bank Holiday — ${item.name}'),
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      showIosToast(
        context,
        message: 'Holiday details copied to clipboard',
        icon: CupertinoIcons.doc_on_clipboard,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final accent = AppColors.accent(brightness);
    final emerald = AppColors.brandEmerald(brightness);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final upcomingList = _holidays
        .where((h) => !h.date.isBefore(today))
        .toList(growable: false);
    final nextHoliday =
        upcomingList.isNotEmpty ? upcomingList.first : _holidays.last;
    final activeYear =
        upcomingList.isNotEmpty ? upcomingList.first.date.year : 2026;

    final filteredList = _holidays.where((h) {
      if (_filter == _HolidayFilter.upcoming) {
        return !h.date.isBefore(today);
      }
      if (_filter == _HolidayFilter.previous) {
        return h.date.isBefore(today);
      }
      if (h.date.year != activeYear) return false;
      return switch (_filter) {
        _HolidayFilter.all => true,
        _HolidayFilter.upcoming => true,
        _HolidayFilter.previous => true,
        _HolidayFilter.national => h.kind == _HolidayKind.national,
        _HolidayFilter.religious => h.kind == _HolidayKind.religious,
        _HolidayFilter.bankHoliday => h.kind == _HolidayKind.bankHoliday,
      };
    }).toList();

    if (_filter == _HolidayFilter.previous) {
      filteredList.sort((a, b) => b.date.compareTo(a.date));
    }

    final grouped = <int, List<_BankHolidayItem>>{};
    for (final h in filteredList) {
      final key = h.date.year * 100 + h.date.month;
      grouped.putIfAbsent(key, () => []).add(h);
      _monthKeys.putIfAbsent(key, GlobalKey.new);
    }

    return Scaffold(
      backgroundColor: AppColors.background(brightness),
      appBar: CupertinoNavigationBar(
        backgroundColor: AppColors.glass(brightness),
        border: Border(
          bottom: BorderSide(color: AppColors.border(brightness), width: 0.5),
        ),
        middle: Text(
          'Bank Holiday Calendar',
          style: AppTextStyles.headline(brightness).copyWith(fontSize: 16),
        ),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () {
            AppHaptics.light();
            Navigator.of(context).pop();
          },
          child: Icon(CupertinoIcons.back, size: 22, color: accent),
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: EdgeInsets.fromLTRB(16, 14, 16, bottomPadding + 28),
        children: [
          // Live Next Upcoming Holiday Hero Card
          GlassContainer(
            borderRadius: BorderRadius.circular(22),
            blurSigma: 22,
            padding: const EdgeInsets.all(16),
            backgroundColor: isDark
                ? const Color(0xCC0D231B)
                : const Color(0xFFF0FAF6),
            borderColor: emerald.withValues(alpha: isDark ? 0.40 : 0.26),
            shadows: const [],
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 58,
                  decoration: BoxDecoration(
                    color: emerald.withValues(alpha: isDark ? 0.26 : 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _shortMonths[nextHoliday.date.month - 1],
                        style: AppTextStyles.categoryTag(brightness).copyWith(
                          fontSize: 9.5,
                          color: emerald,
                        ),
                      ),
                      Text(
                        '${nextHoliday.date.day}',
                        style: AppTextStyles.title2(brightness).copyWith(
                          fontSize: 20,
                          color: emerald,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        '${nextHoliday.date.year}',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: emerald.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'NEXT UPCOMING HOLIDAY',
                            style: AppTextStyles.categoryTag(brightness).copyWith(
                              color: emerald,
                              fontSize: 9.5,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: emerald,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _countdownLabel(nextHoliday.date, today),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (nextHoliday.isLongWeekend)
                            _LongWeekendPill(brightness: brightness),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        nextHoliday.name,
                        style: AppTextStyles.headline(brightness).copyWith(
                          fontSize: 15.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_weekdays[nextHoliday.date.weekday - 1]} · ${nextHoliday.category}',
                        style: AppTextStyles.caption(brightness).copyWith(
                          color: AppColors.textSecondary(brightness),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Interactive Category Filter Pills
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: _HolidayFilter.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 7),
              itemBuilder: (context, i) {
                final f = _HolidayFilter.values[i];
                final selected = _filter == f;
                return BouncingTap(
                  onTap: () {
                    AppHaptics.light();
                    setState(() => _filter = f);
                  },
                  borderRadius: BorderRadius.circular(999),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? accent : AppColors.card(brightness),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: selected ? accent : AppColors.border(brightness),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      f.label,
                      style: AppTextStyles.caption(brightness).copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? Colors.white
                            : AppColors.textPrimary(brightness),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Quick Jump to Month horizontal strip
          if (grouped.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 32,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: grouped.keys.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, i) {
                  final key = grouped.keys.elementAt(i);
                  final monthIdx = (key % 100) - 1;
                  final yr = key ~/ 100;
                  final active = _selectedMonth == key;
                  return BouncingTap(
                    onTap: () => _jumpToMonth(key),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? emerald.withValues(alpha: isDark ? 0.24 : 0.14)
                            : AppColors.neutralFill(brightness),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        (_filter == _HolidayFilter.upcoming ||
                                _filter == _HolidayFilter.previous)
                            ? '${_shortMonths[monthIdx]} \'${yr % 100}'
                            : _shortMonths[monthIdx],
                        style: AppTextStyles.caption(brightness).copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? emerald
                              : AppColors.textSecondary(brightness),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],

          const SizedBox(height: 16),

          if (grouped.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.card(brightness),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border(brightness)),
              ),
              child: Center(
                child: Text(
                  'No holidays match this filter.',
                  style: AppTextStyles.callout(brightness),
                ),
              ),
            )
          else
            for (final entry in grouped.entries) ...[
              Padding(
                key: _monthKeys[entry.key],
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  '${_months[(entry.key % 100) - 1].toUpperCase()} ${entry.key ~/ 100}',
                  style: AppTextStyles.categoryTag(brightness).copyWith(
                    color: AppColors.textSecondary(brightness),
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.card(brightness),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border(brightness)),
                ),
                child: Column(
                  children: [
                    for (int i = 0; i < entry.value.length; i++) ...[
                      _InteractiveHolidayRow(
                        item: entry.value[i],
                        shortMonth: _shortMonths[(entry.key % 100) - 1],
                        weekday: _weekdays[entry.value[i].date.weekday - 1],
                        isPast: entry.value[i].date.isBefore(today),
                        dimPastRow: _filter != _HolidayFilter.previous,
                        isNext: entry.value[i].id == nextHoliday.id,
                        isExpanded: _expandedId == entry.value[i].id,
                        onTap: () {
                          AppHaptics.light();
                          setState(() {
                            _expandedId = _expandedId == entry.value[i].id
                                ? null
                                : entry.value[i].id;
                          });
                        },
                        onShare: () => _shareHoliday(entry.value[i]),
                      ),
                      if (i < entry.value.length - 1)
                        Divider(
                          height: 1,
                          indent: 68,
                          color: AppColors.border(brightness),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

          Center(
            child: Text(
              '* Marked holidays are subject to moon sighting.',
              textAlign: TextAlign.center,
              style: AppTextStyles.caption(brightness).copyWith(
                fontSize: 11,
                color: AppColors.textTertiary(brightness),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LongWeekendPill extends StatelessWidget {
  const _LongWeekendPill({required this.brightness});

  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final isDark = brightness == Brightness.dark;
    final amber = isDark ? AppColors.systemOrangeDark : const Color(0xFFB45309);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: amber.withValues(alpha: isDark ? 0.22 : 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: amber.withValues(alpha: 0.35), width: 0.7),
      ),
      child: Text(
        'Long Weekend!',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: amber,
        ),
      ),
    );
  }
}

class _InteractiveHolidayRow extends StatelessWidget {
  const _InteractiveHolidayRow({
    required this.item,
    required this.shortMonth,
    required this.weekday,
    required this.isPast,
    required this.dimPastRow,
    required this.isNext,
    required this.isExpanded,
    required this.onTap,
    required this.onShare,
  });

  final _BankHolidayItem item;
  final String shortMonth;
  final String weekday;
  final bool isPast;
  final bool dimPastRow;
  final bool isNext;
  final bool isExpanded;
  final VoidCallback onTap;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final emerald = AppColors.brandEmerald(brightness);
    final accent = AppColors.accent(brightness);
    final badgeTint = isNext ? emerald : accent;
    final moonTint =
        isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);

    return Opacity(
      opacity: (isPast && dimPastRow) ? 0.72 : 1.0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 46,
                    decoration: BoxDecoration(
                      color: badgeTint.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          shortMonth,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: badgeTint,
                          ),
                        ),
                        Text(
                          '${item.date.day}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary(brightness),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.name,
                                style: AppTextStyles.headline(brightness).copyWith(
                                  fontSize: 14.5,
                                ),
                              ),
                            ),
                            if (item.isLongWeekend && !isPast) ...[
                              const SizedBox(width: 6),
                              _LongWeekendPill(brightness: brightness),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '$weekday · ${item.category}',
                              style: AppTextStyles.caption(brightness).copyWith(
                                color: AppColors.textSecondary(brightness),
                              ),
                            ),
                            if (item.isMoonSighting)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: moonTint.withValues(
                                    alpha: isDark ? 0.16 : 0.10,
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: moonTint.withValues(alpha: 0.30),
                                    width: 0.6,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      CupertinoIcons.moon_stars_fill,
                                      size: 10,
                                      color: moonTint,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Moon Sighting',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: moonTint,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    isExpanded
                        ? CupertinoIcons.chevron_up
                        : CupertinoIcons.chevron_down,
                    size: 14,
                    color: AppColors.textTertiary(brightness),
                  ),
                ],
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                child: !isExpanded
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(left: 56, top: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.note,
                              style: AppTextStyles.caption(brightness).copyWith(
                                fontSize: 12,
                                height: 1.4,
                                color: AppColors.textPrimary(brightness),
                              ),
                            ),
                            if (item.isMoonSighting) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Moon-sighting notice: Exact date may shift by ±1 day per National Moon Sighting Committee.',
                                style:
                                    AppTextStyles.caption(brightness).copyWith(
                                  fontSize: 11,
                                  color: AppColors.warning(brightness),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            CupertinoButton(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                              onPressed: onShare,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    CupertinoIcons.share,
                                    size: 13,
                                    color: accent,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Share Holiday',
                                    style: AppTextStyles.caption(brightness)
                                        .copyWith(
                                      color: accent,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
