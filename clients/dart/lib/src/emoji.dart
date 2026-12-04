import 'generated/protocol.g.dart';

bool _inRanges(int codePoint, List<int> flatRanges) {
  for (var index = 0; index + 1 < flatRanges.length; index += 2) {
    if (codePoint >= flatRanges[index] && codePoint <= flatRanges[index + 1]) {
      return true;
    }
  }
  return false;
}

bool _isEmojiCodePoint(int codePoint, int? next) {
  if (codePoint >= Protocol.emojiAstralStart) {
    return true;
  }
  if (_inRanges(codePoint, Protocol.emojiDefaultRanges)) {
    return true;
  }
  return _inRanges(codePoint, Protocol.emojiSymbolRanges) &&
      next == Protocol.emojiVariationSelector;
}

bool _isEmojiPart(int codePoint) =>
    codePoint >= Protocol.emojiAstralStart ||
    _inRanges(codePoint, Protocol.emojiDefaultRanges) ||
    _inRanges(codePoint, Protocol.emojiSymbolRanges) ||
    codePoint == Protocol.emojiVariationSelector ||
    codePoint == Protocol.emojiZeroWidthJoiner ||
    codePoint == Protocol.emojiKeycapMark;

bool _isKeycap(List<int> codePoints) {
  if (codePoints.isEmpty ||
      !Protocol.emojiKeycapBases.contains(String.fromCharCode(codePoints[0]))) {
    return false;
  }
  var rest = codePoints.sublist(1);
  if (rest.isNotEmpty && rest.first == Protocol.emojiVariationSelector) {
    rest = rest.sublist(1);
  }
  return rest.isNotEmpty && rest.first == Protocol.emojiKeycapMark;
}

bool _isEmojiToken(String token) {
  final codePoints = token.runes.toList();
  if (codePoints.isEmpty) {
    return false;
  }
  if (_isKeycap(codePoints)) {
    return codePoints.skip(1).every(_isEmojiPart);
  }
  final next = codePoints.length > 1 ? codePoints[1] : null;
  return _isEmojiCodePoint(codePoints.first, next) &&
      codePoints.every(_isEmojiPart);
}

({String emoji, String text}) splitLeadingEmoji(String value) {
  final space = value.indexOf(' ');
  if (space <= 0) {
    return (emoji: '', text: value);
  }
  final token = value.substring(0, space);
  if (!_isEmojiToken(token)) {
    return (emoji: '', text: value);
  }
  return (emoji: token, text: value.substring(space + 1));
}
