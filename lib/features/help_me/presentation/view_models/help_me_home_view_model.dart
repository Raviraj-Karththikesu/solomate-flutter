import 'package:flutter/foundation.dart';

enum HelpRequestSubmissionStatus { invalidInput, unavailable }

class HelpMeHomeViewModel extends ChangeNotifier {
  static const int maxDescriptionLength = 500;

  String _description = '';
  bool _shareLocation = false;
  bool _showErrors = false;

  String get description => _description;
  bool get shareLocation => _shareLocation;
  bool get showErrors => _showErrors;

  int get descriptionLength => _description.runes.length;

  bool get hasValidDescription =>
      _description.trim().isNotEmpty &&
      descriptionLength <= maxDescriptionLength;

  bool get canSubmit => hasValidDescription;

  void updateDescription(String value) {
    _description = value;
    notifyListeners();
  }

  void updateShareLocation(bool value) {
    if (_shareLocation == value) return;
    _shareLocation = value;
    notifyListeners();
  }

  HelpRequestSubmissionStatus submit() {
    _showErrors = true;
    notifyListeners();

    if (!canSubmit) {
      return HelpRequestSubmissionStatus.invalidInput;
    }

    return HelpRequestSubmissionStatus.unavailable;
  }

  void reset() {
    _description = '';
    _shareLocation = false;
    _showErrors = false;
    notifyListeners();
  }
}
