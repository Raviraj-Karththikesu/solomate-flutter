/// Owner IDs are never included in mutation requests; the backend derives ownership
/// from the authenticated Traveler principal.
final class EmergencyContact {
  const EmergencyContact({
    required this.contactId,
    required this.name,
    required this.phoneNumber,
    required this.countryCode,
  });

  final String contactId;
  final String name;
  final String phoneNumber;
  final String countryCode;
}

final class ContactDraft {
  const ContactDraft({
    required this.name,
    required this.phoneNumber,
    required this.countryCode,
  });

  final String name;
  final String phoneNumber;
  final String countryCode;

  Map<String, Object?> toJson() {
    final cleanName = name.trim();
    final cleanPhone = phoneNumber.trim();
    final cleanCountry = countryCode.trim();
    if (cleanName.isEmpty ||
        cleanName.length > 120 ||
        cleanPhone.isEmpty ||
        cleanPhone.length > 30 ||
        !RegExp(r'^(?:\+[1-9][0-9]{1,14}|[0-9]+)$').hasMatch(cleanPhone) ||
        !RegExp(r'^[A-Z]{2}$').hasMatch(cleanCountry)) {
      throw const FormatException('Invalid emergency contact details.');
    }
    return {
      'name': cleanName,
      'phoneNumber': cleanPhone,
      'countryCode': cleanCountry,
    };
  }
}

final class TravelInterest {
  const TravelInterest({required this.interestId, required this.name});
  final String interestId;
  final String name;
}

final class SavedPlace {
  const SavedPlace({
    required this.attractionId,
    required this.districtId,
    required this.name,
    required this.description,
    required this.isActive,
  });

  final String attractionId;
  final String districtId;
  final String name;
  final String? description;
  final bool isActive;
}
