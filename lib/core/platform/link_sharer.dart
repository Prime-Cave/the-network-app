import 'package:share_plus/share_plus.dart';

/// Hands a link to the phone's share sheet (spec F5: "Use the OS share
/// sheet for third-party apps").
abstract interface class LinkSharer {
  Future<void> shareLink(String link, {String? text});
}

/// [LinkSharer] using share_plus.
class SystemLinkSharer implements LinkSharer {
  const SystemLinkSharer();

  @override
  Future<void> shareLink(String link, {String? text}) async {
    await SharePlus.instance.share(
      ShareParams(text: text == null ? link : '$text\n$link'),
    );
  }
}
