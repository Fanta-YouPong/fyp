import '../../../core/models/player_model.dart';

enum PlayerSort {
  prezzoDesc('Prezzo ↓'),
  prezzoAsc('Prezzo ↑'),
  mediaDesc('Media ↓'),
  nomeAsc('Nome A-Z'),
  nomeDesc('Nome Z-A');

  const PlayerSort(this.label);

  final String label;
}

typedef MarketPriceRange = ({int min, int max});

/// Sessione di esplorazione di una singola vista del listino.
///
/// Il catalogo completo serve già alla verifica del budget di completamento.
/// La ricerca e le pagine di presentazione non producono ulteriori letture.
class MarketCatalogView {
  static const pageSize = 30;

  String searchInput = '';
  int category = 0;
  String gender = 'Tutti';
  String? tier;
  MarketPriceRange? price;
  bool hideRoster = false;
  PlayerSort sort = PlayerSort.prezzoDesc;

  int visibleLimit = pageSize;
  List<PlayerModel>? _catalog;
  Map<String, String> _searchNames = const {};
  List<PlayerModel>? _categoryPlayers;
  int? _cachedCategory;
  MarketPriceRange _bounds = (min: 0, max: 0);
  List<String> _tiers = const [];

  void resetPage() => visibleLimit = pageSize;

  void loadMore() => visibleLimit += pageSize;

  void clearFilters() {
    searchInput = '';
    category = 0;
    gender = 'Tutti';
    tier = null;
    price = null;
    hideRoster = false;
    resetPage();
  }

  List<PlayerModel> playersInCategory(List<PlayerModel> catalog, int category) {
    if (!identical(catalog, _catalog)) {
      _catalog = catalog;
      _cachedCategory = null;
    }
    if (_cachedCategory != category) {
      _cachedCategory = category;
      final players = category == 0
          ? catalog
          : catalog.where((player) => player.categoria == category).toList();
      _categoryPlayers = players;
      final tiers = <String>{};
      final searchNames = <String, String>{};
      var min = players.isEmpty ? 0 : players.first.prezzo;
      var max = min;
      for (final player in players) {
        searchNames[player.id] = _searchName(player.nome);
        if (player.prezzo < min) min = player.prezzo;
        if (player.prezzo > max) max = player.prezzo;
        final tier = player.fascia;
        if (tier != null && tier.isNotEmpty) tiers.add(tier);
      }
      _bounds = (min: min, max: max);
      _tiers = tiers.toList()..sort();
      _searchNames = searchNames;
    }
    return _categoryPlayers!;
  }

  /// Call after [playersInCategory] to get bounds for the current category.
  MarketPriceRange get bounds => _bounds;

  List<String> get tiers => _tiers;

  String? get effectiveTier => tiers.contains(tier) ? tier : null;

  MarketPriceRange? get effectivePrice {
    final selected = price;
    if (selected == null) return null;
    final min = selected.min.clamp(bounds.min, bounds.max);
    final max = selected.max.clamp(min, bounds.max);
    return (min: min, max: max);
  }

  List<PlayerModel> matching(
    List<PlayerModel> players, {
    required String query,
    Set<String> rosterIds = const {},
  }) {
    final normalized = _searchName(query);
    final words = normalized.isEmpty ? const <String>[] : normalized.split(' ');
    final selectedTier = effectiveTier;
    final selectedPrice = effectivePrice;
    return players.where((player) {
      final name = _nameOf(player);
      return (gender == 'Tutti' || player.sesso == gender) &&
          (selectedTier == null || player.fascia == selectedTier) &&
          (selectedPrice == null ||
              (player.prezzo >= selectedPrice.min &&
                  player.prezzo <= selectedPrice.max)) &&
          (!hideRoster || !rosterIds.contains(player.id)) &&
          words.every(name.contains);
    }).toList()..sort(_compare);
  }

  int _compare(PlayerModel a, PlayerModel b) {
    final comparison = switch (sort) {
      PlayerSort.prezzoDesc => b.prezzo.compareTo(a.prezzo),
      PlayerSort.prezzoAsc => a.prezzo.compareTo(b.prezzo),
      PlayerSort.mediaDesc => _compareMedia(a.media, b.media),
      PlayerSort.nomeAsc => 0,
      PlayerSort.nomeDesc => _nameOf(b).compareTo(_nameOf(a)),
    };
    if (comparison != 0) return comparison;
    final name = _nameOf(a).compareTo(_nameOf(b));
    return name != 0 ? name : a.id.compareTo(b.id);
  }

  String _nameOf(PlayerModel player) =>
      _searchNames[player.id] ?? _searchName(player.nome);
}

int _compareMedia(double? a, double? b) {
  if (b == null || !b.isFinite) return a == null || !a.isFinite ? 0 : -1;
  if (a == null || !a.isFinite) return 1;
  return b.compareTo(a);
}

const _variants = {
  'a': 'àáâãäåāăą',
  'c': 'çćč',
  'e': 'èéêëēėęě',
  'i': 'ìíîïīı',
  'l': 'ł',
  'n': 'ñńň',
  'o': 'òóôõöøōő',
  's': 'śšş',
  'u': 'ùúûüūůű',
  'y': 'ýÿ',
  'z': 'źżž',
};
final _foldedLetters = {
  for (final entry in _variants.entries)
    for (final char in entry.value.split('')) char: entry.key,
  'æ': 'ae',
  'œ': 'oe',
  'ß': 'ss',
};
final _combiningMarks = RegExp(r'[\u0300-\u036f]');
final _wordSeparators = RegExp(r'[\s\-\u2010-\u2015\u2018\u2019.\x27]+');

String _searchName(String input) => input
    .toLowerCase()
    .replaceAll(_combiningMarks, '')
    .split('')
    .map((char) => _foldedLetters[char] ?? char)
    .join()
    .replaceAll(_wordSeparators, ' ')
    .trim();
