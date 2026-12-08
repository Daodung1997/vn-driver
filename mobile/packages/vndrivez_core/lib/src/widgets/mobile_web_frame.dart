import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'brand_logo.dart';

/// Wraps a mobile Flutter app inside a realistic centered smartphone viewport (436px wide)
/// when previewed on wide desktop web browsers (> 560px), while remaining 100% full-screen
/// native on actual Android/iOS devices and phone viewports.
class MobileWebFrame extends StatelessWidget {
  final String appBadge;
  final Color accentColor;
  final VnDriveZBrandVariant? brandVariant;
  final Widget child;

  const MobileWebFrame({
    super.key,
    required this.appBadge,
    required this.accentColor,
    this.brandVariant,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) {
      return child;
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= 560 || constraints.maxHeight <= 420) {
          return child;
        }

        final showTopBadge = constraints.maxHeight >= 540;
        final reservedVertical = showTopBadge ? 38.0 : 14.0;
        final maxAllowedHeight = (constraints.maxHeight - reservedVertical).clamp(240.0, 920.0);
        final frameHeight = maxAllowedHeight;
        final frameWidth = 436.0.clamp(320.0, constraints.maxWidth - 20);
        final mq = MediaQuery.of(context);

        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF090D16), Color(0xFF131C2E), Color(0xFF0F172A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top Studio Preview Pill
              if (showTopBadge)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (brandVariant != null)
                        VnDriveZBrandLogo(
                          variant: brandVariant!,
                          size: 18,
                          showShadow: false,
                        )
                      else
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: accentColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      const SizedBox(width: 8),
                      Text(
                        appBadge,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),

              // Smartphone Bezel Viewport
              Container(
                width: frameWidth,
                height: frameHeight,
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(36),
                  border: Border.all(
                    color: const Color(0xFF334155),
                    width: 4,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x80000000),
                      blurRadius: 36,
                      offset: Offset(0, 16),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: MediaQuery(
                    data: mq.copyWith(
                      size: Size(frameWidth - 8, frameHeight - 8),
                    ),
                    child: child,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
