enum MessageAttachmentType { image, document, location, contact, unknown }

class MessageAttachment {
  MessageAttachment({
    required this.id,
    required this.type,
    this.fileName,
    this.mimeType,
    this.sizeInBytes,
    this.contentReference,
    this.latitude,
    this.longitude,
    this.contactName,
    this.contactPhone,
  }) {
    if (sizeInBytes != null && sizeInBytes! < 0) {
      throw ArgumentError.value(
        sizeInBytes,
        'sizeInBytes',
        'Attachment size cannot be negative.',
      );
    }

    if ((latitude == null) != (longitude == null)) {
      throw ArgumentError('Latitude and longitude must be supplied together.');
    }

    if (latitude != null &&
        (!latitude!.isFinite || latitude! < -90 || latitude! > 90)) {
      throw ArgumentError.value(latitude, 'latitude', 'Invalid latitude.');
    }

    if (longitude != null &&
        (!longitude!.isFinite || longitude! < -180 || longitude! > 180)) {
      throw ArgumentError.value(longitude, 'longitude', 'Invalid longitude.');
    }
  }

  final String id;
  final MessageAttachmentType type;

  final String? fileName;
  final String? mimeType;
  final int? sizeInBytes;
  final String? contentReference;

  final double? latitude;
  final double? longitude;

  final String? contactName;
  final String? contactPhone;

  bool get hasLocation =>
      type == MessageAttachmentType.location &&
      latitude != null &&
      longitude != null;

  bool get hasFileReference =>
      (type == MessageAttachmentType.image ||
          type == MessageAttachmentType.document) &&
      (contentReference?.trim().isNotEmpty ?? false);
}
