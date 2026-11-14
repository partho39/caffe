import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'web_ad_widget_stub.dart' if (dart.library.html) 'web_ad_widget_web.dart';

class WebAdWidget extends StatelessWidget {
  const WebAdWidget({super.key});

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return const SizedBox.shrink();
    return buildWebAdWidget();
  }
}
