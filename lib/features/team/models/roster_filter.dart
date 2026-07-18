import '../../../core/models/player_model.dart';

class RosterFilter {
  const RosterFilter({this.query = '', this.category, this.gender});

  final String query;
  final int? category;
  final String? gender;
}

List<PlayerModel> filterRoster(List<PlayerModel> source, RosterFilter filter) {
  final query = filter.query.trim().toLowerCase();
  final result = source.where((player) {
    final matchesName =
        query.isEmpty || player.nome.toLowerCase().contains(query);
    final matchesCategory =
        filter.category == null || player.categoria == filter.category;
    final matchesGender =
        filter.gender == null || player.sesso == filter.gender;
    return matchesName && matchesCategory && matchesGender;
  }).toList();

  result.sort((a, b) {
    final rankOrder = a.rank.compareTo(b.rank);
    if (rankOrder != 0) return rankOrder;
    return a.nome.toLowerCase().compareTo(b.nome.toLowerCase());
  });
  return result;
}
