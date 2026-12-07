/// Current is the last chosen destination, not proof of physical location.
/// Visited/Skipped are explicit traveler confirmations.
bool isOpenTripStop(String status) => status == 'Pending' || status == 'Current';

int nextTripStopIndex(List<String> statuses) {
  final current = statuses.indexOf('Current');
  return current >= 0 ? current : statuses.indexWhere(isOpenTripStop);
}
