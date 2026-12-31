import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/haptics.dart';
import 'widgets/bookmarks_view.dart';

/// Dedicated Bookmarks library page navigated from the More tab.
class BookmarksScreen extends StatelessWidget {
  const BookmarksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = AppColors.accent(brightness);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppColors.background(brightness),
      appBar: CupertinoNavigationBar(
        backgroundColor: AppColors.glass(brightness),
        border: Border(
          bottom: BorderSide(color: AppColors.border(brightness), width: 0.5),
        ),
        middle: Text(
          'Bookmarks',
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
        padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPadding + 28),
        children: const [
          BookmarksView(),
        ],
      ),
    );
  }
}
