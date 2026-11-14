import 'package:flutter/material.dart';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import '../../core/theme/app_theme.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

Widget buildWebAdWidget() {
  const String viewId = 'adsense-infeed-coffee-shop-3209007794';
  try {
    // ignore: undefined_prefixed_name
    ui_web.platformViewRegistry.registerViewFactory(viewId, (int id) {
      final html.DivElement div = html.DivElement()
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.textAlign = 'center'
        ..style.overflow = 'hidden';

      final html.Element ins = html.Element.tag('ins')
        ..classes.add('adsbygoogle')
        ..style.display = 'block'
        ..setAttribute('data-ad-client', 'ca-pub-7651391805306938')
        ..setAttribute('data-ad-slot', '3209007794')
        ..setAttribute('data-ad-format', 'fluid')
        ..setAttribute('data-ad-layout-key', '-6t+ed+2i-1n-4w');

      final html.ScriptElement script = html.ScriptElement()
        ..innerHtml = '(adsbygoogle = window.adsbygoogle || []).push({});';

      div.append(ins);
      div.append(script);
      return div;
    });
  } catch (e) {
    // Already registered
  }

  return Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: [
          AppTheme.accentGold.withValues(alpha: 0.15),
          AppTheme.primaryBrown.withValues(alpha: 0.05),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppTheme.accentGold.withValues(alpha: 0.4), width: 1.2),
      boxShadow: [
        BoxShadow(
          color: AppTheme.primaryBrown.withValues(alpha: 0.1),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: const Stack(
        children: [
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FaIcon(FontAwesomeIcons.mugHot, size: 28, color: AppTheme.primaryBrown),
                SizedBox(height: 4),
                Text('Sponsored', style: TextStyle(fontSize: 10, color: AppTheme.lightBrown, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          SizedBox.expand(
            child: HtmlElementView(viewType: viewId),
          ),
        ],
      ),
    ),
  );
}
