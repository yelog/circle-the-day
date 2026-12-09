import 'package:material_ui/material_ui.dart';

import '../../data/event_repository.dart';
import '../../domain/date_math.dart';
import '../../domain/day_event.dart';
import '../../domain/event_occurrence.dart';
import '../../domain/widget_background.dart';
import '../app_theme.dart';
import '../editor/event_editor.dart';
import '../widgets/countdown_format_picker.dart';
import '../widgets/day_card.dart';
import '../widgets/page_background_picker.dart';
import '../widgets/paper_backdrop.dart';
import '../widgets/widget_preview_dialog.dart';

class DayDetailPage extends StatelessWidget {
  const DayDetailPage({
    super.key,
    required this.repository,
    required this.eventId,
    required this.today,
    this.onCompact,
  });

  final EventRepository repository;
  final String? eventId;
  final DateTime today;
  final VoidCallback? onCompact;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: repository,
      builder: (context, _) {
        final event = repository.eventById(eventId);
        if (eventId != null && event == null) {
          return const Scaffold(body: SizedBox.shrink());
        }
        return Scaffold(
          body: PaperBackdrop(
            background: repository.cardBackground(
              event?.id,
              repository.detailBackground,
            ),
            child: SafeArea(
              child: Column(
                children: [
                  _MobileDetailHeader(
                    repository: repository,
                    today: today,
                    eventId: event?.id,
                    onClose: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: DayDetailView(
                      repository: repository,
                      event: event,
                      today: today,
                      embedded: false,
                      onCompact: onCompact,
                      onDeleted: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MobileDetailHeader extends StatelessWidget {
  const _MobileDetailHeader({
    required this.onClose,
    required this.repository,
    required this.today,
    required this.eventId,
  });

  final VoidCallback onClose;
  final EventRepository repository;
  final DateTime today;
  final String? eventId;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 12, 2),
      child: Row(
        children: [
          IconButton(
            onPressed: onClose,
            tooltip: '返回',
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          Text(
            '日子详情',
            style: TextStyle(
              color: palette.ink,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          PageBackgroundButton(
            repository: repository,
            target: BackgroundTarget.detail,
            today: today,
            previewEventId: eventId,
            usePinnedPreview: false,
          ),
        ],
      ),
    );
  }
}

class DayDetailView extends StatelessWidget {
  const DayDetailView({
    super.key,
    required this.repository,
    required this.event,
    required this.today,
    required this.embedded,
    this.onDeleted,
    this.onCompact,
  });

  final EventRepository repository;
  final DayEvent? event;
  final DateTime today;
  final bool embedded;
  final VoidCallback? onDeleted;
  final VoidCallback? onCompact;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final annual = event == null;
    final occurrence = event == null
        ? null
        : resolveEvent(event!, today, defaultFormat: repository.defaultFormat);
    final progress = annual
        ? YearProgress.forDate(today, format: repository.yearFormat)
        : null;
    final selectedFormat = annual
        ? repository.yearFormatOverride
        : event!.format;
    final formatLabel =
        selectedFormat?.label ??
        '跟随默认 · ${repository.defaultFormat?.label ?? automaticFormatLabel}';
    final pinned = repository.pinnedId == event?.id;
    final currentHomeCard = annual ? repository.pinnedId == null : pinned;
    if (annual && !repository.annualProgressVisible) {
      return Center(
        child: Text(
          '年度进度已删除',
          style: TextStyle(color: palette.mutedInk, fontSize: 14),
        ),
      );
    }
    final pinActionLabel = annual
        ? '设为主卡'
        : pinned
        ? '恢复年度主卡'
        : '设为主卡';
    final showPinAction = !annual || repository.pinnedId != null;
    void openPreview() => showWidgetPreview(
      context,
      repository: repository,
      today: today,
      eventId: event?.id,
    );
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        embedded ? 44 : 20,
        embedded ? 40 : 16,
        embedded ? 44 : 20,
        36,
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (embedded)
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          annual ? '年度进度' : '日子详情',
                          style: TextStyle(
                            color: palette.mutedInk,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      PageBackgroundButton(
                        repository: repository,
                        target: BackgroundTarget.detail,
                        today: today,
                        previewEventId: event?.id,
                        usePinnedPreview: false,
                      ),
                    ],
                  ),
                ),
              if (annual)
                DayCard.annual(
                  progress: progress!,
                  background: repository.detailBackground,
                  badgeLabel: currentHomeCard ? '当前主卡' : null,
                )
              else
                DayCard.event(
                  event: event!,
                  occurrence: occurrence!,
                  background: repository.cardBackground(
                    event!.id,
                    repository.detailBackground,
                  ),
                  badgeLabel: currentHomeCard ? '当前主卡' : null,
                ),
              const SizedBox(height: 24),
              _FactSection(
                annual: annual,
                event: event,
                occurrence: occurrence,
                progress: progress,
                formatLabel: formatLabel,
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  if (onCompact != null)
                    FilledButton.icon(
                      onPressed: onCompact,
                      icon: const Icon(
                        Icons.picture_in_picture_alt_rounded,
                        size: 18,
                      ),
                      label: const Text('打开置顶小窗'),
                    )
                  else
                    FilledButton.icon(
                      onPressed: annual
                          ? () => changeStoredCountdownFormat(
                              context,
                              repository: repository,
                              today: today,
                              annual: true,
                            )
                          : () => _edit(context),
                      icon: Icon(
                        annual ? Icons.tune_rounded : Icons.edit_outlined,
                        size: 18,
                      ),
                      label: Text(annual ? '年度进度格式' : '编辑'),
                    ),
                  if (onCompact != null)
                    OutlinedButton.icon(
                      onPressed: openPreview,
                      icon: const Icon(Icons.photo_outlined, size: 17),
                      label: const Text('小窗背景'),
                    ),
                  if (onCompact != null && !annual)
                    OutlinedButton.icon(
                      onPressed: () => _edit(context),
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const Text('编辑'),
                    ),
                  if (!annual)
                    OutlinedButton.icon(
                      onPressed: () => showEventCoverPicker(
                        context,
                        repository: repository,
                        eventId: event!.id,
                        today: today,
                      ),
                      icon: const Icon(Icons.wallpaper_rounded, size: 17),
                      label: const Text('日子封面'),
                    ),
                  if (showPinAction)
                    OutlinedButton.icon(
                      onPressed: () => _togglePinned(context, pinned),
                      icon: Icon(
                        pinned && !annual
                            ? Icons.push_pin_rounded
                            : Icons.push_pin_outlined,
                        size: 17,
                      ),
                      label: Text(pinActionLabel),
                    ),
                  if (onCompact == null)
                    OutlinedButton.icon(
                      onPressed: openPreview,
                      icon: const Icon(Icons.widgets_outlined, size: 17),
                      label: const Text('小组件预览'),
                    ),
                ],
              ),
              if (!annual) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => _confirmDelete(context),
                    style: TextButton.styleFrom(
                      foregroundColor: palette.accent,
                    ),
                    child: const Text('删除这个日子'),
                  ),
                ),
              ] else if (repository.annualProgressVisible) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => _confirmDeleteAnnual(context),
                    style: TextButton.styleFrom(
                      foregroundColor: palette.accent,
                    ),
                    child: const Text('删除年度进度'),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 13,
                    color: palette.faintInk,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '只保存在这台设备上',
                    style: TextStyle(color: palette.faintInk, fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context) async {
    await showEventEditor(
      context,
      today: today,
      event: event,
      defaultFormat: repository.defaultFormat,
      background: repository.cardBackground(
        event?.id,
        repository.detailBackground,
      ),
      persist: repository.saveEvent,
    );
  }

  Future<void> _togglePinned(BuildContext context, bool pinned) async {
    try {
      await repository.pin(pinned ? null : event?.id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('主卡保存失败，请重试')));
      }
      return;
    }
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(pinned ? '首页已恢复为年度进度' : '已设为首页主卡')));
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这个日子？'),
        content: Text('“${event!.title}”会从这台设备移除，无法撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('保留'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    try {
      await repository.deleteEvent(event!.id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('删除失败，日期已保留')));
      }
      return;
    }
    onDeleted?.call();
  }

  Future<void> _confirmDeleteAnnual(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除年度进度？'),
        content: const Text('首页和系统小组件将不再显示年度进度，无法撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('保留'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await repository.deleteAnnualProgress();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('删除失败，请重试')));
      }
      return;
    }
    if (!context.mounted) return;
    onDeleted?.call();
  }
}

class _FactSection extends StatelessWidget {
  const _FactSection({
    required this.annual,
    required this.event,
    required this.occurrence,
    required this.progress,
    required this.formatLabel,
  });

  final bool annual;
  final DayEvent? event;
  final EventOccurrence? occurrence;
  final YearProgress? progress;
  final String formatLabel;

  @override
  Widget build(BuildContext context) {
    final facts = <(String, String)>[];
    if (annual) {
      facts.addAll([
        ('今年进度', '第 ${progress!.dayNumber} / ${progress!.totalDays} 天'),
        ('剩余天数', '${progress!.daysLeft} 天'),
        ('计数方式', '不含今天，数到 12 月 31 日'),
        ('更新', '每年 1 月 1 日重新开始'),
      ]);
    } else {
      final current = event!;
      final result = occurrence!;
      if (current.isLunar) {
        facts.add(('农历', '${current.lunarYear} 年 ${lunarRuleNote(current)}'));
      }
      if (current.type == DayEventType.anniversary) {
        if (current.isLunar) {
          facts.add(('重复', '每年同一农历日期'));
          facts.add(('闰月规则', '没有同名闰月时按普通月过'));
          facts.add(('小月规则', '当月没有三十时按廿九过'));
        } else {
          facts.add(('起始日期', formatChineseDate(current.date!)));
          facts.add((
            '重复',
            current.date!.month == 2 && current.date!.day == 29
                ? '每年，平年按 2 月 28 日'
                : '每年同一公历日期',
          ));
        }
        facts.add(('下一次', formatChineseDate(result.targetDate)));
        if (current.anniversaryKind != AnniversaryKind.yearly) {
          facts.add((
            current.anniversaryKind == AnniversaryKind.birthday ? '年龄' : '周年',
            result.note,
          ));
        }
      } else if (current.type == DayEventType.monthly) {
        if (!current.isLunar) {
          facts.add(('起始日期', formatChineseDate(current.date!)));
        }
        facts.add(('重复', result.note));
        if (current.isLunar) {
          facts.add(('闰月规则', '闰月也重复'));
          if (current.lunarDay == 30) facts.add(('小月规则', '小月按廿九过'));
        } else if (current.date!.day > 28) {
          facts.add(('短月规则', '当月没有这一天时，按月末计算'));
        }
        facts.add(('下一次', formatChineseDate(result.targetDate)));
      } else if (current.type == DayEventType.dueDate) {
        facts.add(('预产日期', formatChineseDate(result.targetDate)));
        facts.add(('当天', '显示“今天”'));
      } else {
        facts.add(('目标日期', formatChineseDate(result.targetDate)));
        if (result.isPast) {
          facts.add(('状态', '已经过去 ${result.compactValue}'));
        }
      }
    }
    facts.add(('倒计时格式', formatLabel));
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: AppPalette.of(context).rule)),
      ),
      child: Column(
        children: [
          for (final fact in facts) _FactRow(label: fact.$1, value: fact.$2),
        ],
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.rule)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: TextStyle(
                color: palette.mutedInk,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: palette.ink,
                fontSize: 13,
                height: 1.45,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
