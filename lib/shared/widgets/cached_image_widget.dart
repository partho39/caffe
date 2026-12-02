import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../core/theme/app_theme.dart';

class CachedImageWidget extends StatelessWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const CachedImageWidget({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  /// Validates that a non-empty image URL uses HTTPS and is not a private
  /// R2 S3 API endpoint (*.r2.cloudflarestorage.com).
  static String? validateImageUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return 'Invalid image URL format. Must start with https://';
    }
    if (uri.scheme.toLowerCase() != 'https') {
      return 'Image URL must use https:// (found ${uri.scheme}://)';
    }

    final host = uri.host.toLowerCase();
    if (host == 'r2.cloudflarestorage.com' ||
        host.endsWith('.r2.cloudflarestorage.com')) {
      return 'Use your R2 public domain (pub-xxxx.r2.dev or custom domain), not r2.cloudflarestorage.com';
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final trimmedUrl = imageUrl.trim();
    if (trimmedUrl.isEmpty) {
      return _wrapWithBorderRadius(_buildPlaceholder());
    }

    final validationError = validateImageUrl(trimmedUrl);
    if (validationError != null) {
      debugPrint('Invalid image URL [$trimmedUrl]: $validationError');
      return _wrapWithBorderRadius(_buildErrorPlaceholder());
    }

    final Widget imageWidget = kIsWeb
        ? Image.network(
            trimmedUrl,
            width: width,
            height: height,
            fit: fit,
            webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded || frame != null) {
                return child;
              }
              return _buildLoadingPlaceholder();
            },
            errorBuilder: (context, error, stackTrace) {
              debugPrint('Image.network load error for URL [$trimmedUrl]: $error');
              return _buildErrorPlaceholder();
            },
          )
        : CachedNetworkImage(
            imageUrl: trimmedUrl,
            width: width,
            height: height,
            fit: fit,
            placeholder: (context, url) => _buildLoadingPlaceholder(),
            errorWidget: (context, url, error) {
              debugPrint('CachedNetworkImage load error for URL [$url]: $error');
              return _buildErrorPlaceholder();
            },
          );

    return _wrapWithBorderRadius(imageWidget);
  }

  Widget _wrapWithBorderRadius(Widget child) {
    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: child,
      );
    }
    return child;
  }

  Widget _buildLoadingPlaceholder() {
    return Container(
      width: width,
      height: height,
      color: AppTheme.lightBrown.withValues(alpha: 0.1),
      child: const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppTheme.primaryBrown,
          ),
        ),
      ),
    );
  }

  Widget _buildErrorPlaceholder() {
    return Container(
      width: width,
      height: height,
      color: AppTheme.lightBrown.withValues(alpha: 0.1),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(4.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              FaIcon(FontAwesomeIcons.triangleExclamation, color: Colors.orange, size: 20),
              SizedBox(height: 4),
              Text(
                'Load Error',
                style: TextStyle(fontSize: 9, color: AppTheme.lightBrown),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      width: width,
      height: height,
      color: AppTheme.lightBrown.withValues(alpha: 0.1),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            FaIcon(FontAwesomeIcons.mugHot, color: AppTheme.primaryBrown, size: 24),
          ],
        ),
      ),
    );
  }
}
