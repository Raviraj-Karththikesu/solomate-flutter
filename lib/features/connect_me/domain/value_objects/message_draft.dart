class MessageDraft {
  MessageDraft(String input) : text = input.trim();

  final String text;

  bool get isEmpty => text.isEmpty;

  bool get canSend => text.isNotEmpty;
}
