class DiscoveryFilters {
  DiscoveryFilters({
    String search = '',
    Iterable<String> selectedInterests = const [],
    this.tripMatch = false,
    this.nearMe = false,
  }) : search = search.trim(),
       selectedInterests = Set<String>.unmodifiable(
         selectedInterests
             .map((interest) => interest.trim())
             .where((interest) => interest.isNotEmpty),
       );

  final String search;
  final Set<String> selectedInterests;

  final bool tripMatch;
  final bool nearMe;

  bool get hasSearch => search.isNotEmpty;

  bool get hasInterestFilters => selectedInterests.isNotEmpty;

  bool get hasActiveFilters =>
      hasSearch || hasInterestFilters || tripMatch || nearMe;

  DiscoveryFilters copyWith({
    String? search,
    Iterable<String>? selectedInterests,
    bool? tripMatch,
    bool? nearMe,
  }) {
    return DiscoveryFilters(
      search: search ?? this.search,
      selectedInterests: selectedInterests ?? this.selectedInterests,
      tripMatch: tripMatch ?? this.tripMatch,
      nearMe: nearMe ?? this.nearMe,
    );
  }

  DiscoveryFilters clear() => DiscoveryFilters();
}
