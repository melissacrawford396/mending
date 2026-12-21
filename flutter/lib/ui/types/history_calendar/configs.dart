/// Month, week, or last 3 days on the History calendar.
enum HistoryView { month, week, last3 }

/// One History calendar view.
class HistoryViewConfig {
  const HistoryViewConfig({required this.view, required this.label});

  final HistoryView view;
  final String label;
}

const historyMonthConfig = HistoryViewConfig(
  view: HistoryView.month,
  label: 'Month',
);

const historyWeekConfig = HistoryViewConfig(
  view: HistoryView.week,
  label: 'Week',
);

const historyLast3Config = HistoryViewConfig(
  view: HistoryView.last3,
  label: 'Last 3 days',
);

const historyViewConfigs = [
  historyMonthConfig,
  historyWeekConfig,
  historyLast3Config,
];

HistoryViewConfig historyViewConfig(HistoryView view) {
  return switch (view) {
    HistoryView.month => historyMonthConfig,
    HistoryView.week => historyWeekConfig,
    HistoryView.last3 => historyLast3Config,
  };
}
