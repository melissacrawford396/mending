/// Default tab ids. They match the old Home `kind` values so an old save lands
/// on the same named lists.
const homeTabMainId = 'main';
const homeTabWarmupId = 'warmup';
const homeTabCooldownId = 'cooldown';

var _nextHomeTab = 0;

String newHomeTabId() {
  _nextHomeTab += 1;
  return 'tab-${DateTime.now().microsecondsSinceEpoch}-$_nextHomeTab';
}

/// One named list on Home. [id] is stored on each routine as `kind`.
class HomeTab {
  const HomeTab({required this.id, required this.name});

  final String id;
  final String name;

  HomeTab copyWith({String? name}) {
    return HomeTab(id: id, name: name ?? this.name);
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  factory HomeTab.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String? ?? '';
    final name = (json['name'] as String? ?? '').trim();
    return HomeTab(id: id, name: name.isEmpty ? 'Tab' : name);
  }
}

/// Main, Warmup, and Cooldown. Used when a profile has no saved tabs.
List<HomeTab> defaultHomeTabs() {
  return const [
    HomeTab(id: homeTabMainId, name: 'Main'),
    HomeTab(id: homeTabWarmupId, name: 'Warmup'),
    HomeTab(id: homeTabCooldownId, name: 'Cooldown'),
  ];
}

/// A missing or empty `kind` stays on Main. Any other string is a tab id.
String parseRoutineTab(Object? value) {
  if (value is! String || value.isEmpty) return homeTabMainId;
  return value;
}

/// Tabs for [profileId]. A missing or empty list is the three defaults.
List<HomeTab> tabsForProfile(
  Map<String, List<HomeTab>> homeTabs,
  String profileId,
) {
  final saved = homeTabs[profileId];
  if (saved == null || saved.isEmpty) return defaultHomeTabs();
  return saved;
}

/// Reads the saved `homeTabs` map. A bad row is skipped.
Map<String, List<HomeTab>> homeTabsFromJson(Object? raw) {
  if (raw is! Map) return {};
  final next = <String, List<HomeTab>>{};
  for (final entry in raw.entries) {
    final profileId = entry.key;
    if (profileId is! String || profileId.isEmpty) continue;
    final rows = <HomeTab>[];
    final seen = <String>{};
    for (final row in entry.value is List ? entry.value as List : const []) {
      if (row is! Map) continue;
      try {
        final tab = HomeTab.fromJson(Map<String, dynamic>.from(row));
        if (tab.id.isEmpty || seen.contains(tab.id)) continue;
        seen.add(tab.id);
        rows.add(tab);
      } on Object {
        continue;
      }
    }
    if (rows.isNotEmpty) next[profileId] = rows;
  }
  return next;
}

Map<String, dynamic> homeTabsToJson(Map<String, List<HomeTab>> homeTabs) {
  return {
    for (final entry in homeTabs.entries)
      entry.key: [for (final tab in entry.value) tab.toJson()],
  };
}

/// The tab that holds [kind]. An unknown id uses the first tab.
HomeTab tabForKind(List<HomeTab> tabs, String kind) {
  for (final tab in tabs) {
    if (tab.id == kind) return tab;
  }
  return tabs.first;
}
