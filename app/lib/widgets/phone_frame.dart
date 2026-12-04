import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../theme.dart';

/// On a desktop browser the app is shown inside a phone-sized frame so it looks
/// and behaves like the Android app. On a narrow (real phone) viewport the frame
/// disappears and the app fills the screen.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});

  final Widget child;

  static const double _phoneWidth = 400;
  static const double _phoneHeight = 850;

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return child;

    final Size size = MediaQuery.sizeOf(context);
    final bool roomForFrame =
        size.width >= _phoneWidth + 80 && size.height >= _phoneHeight + 80;

    if (!roomForFrame) {
      return child;
    }

    return ColoredBox(
      color: const Color(0xFF0B1220),
      child: Center(
        child: Container(
          width: _phoneWidth,
          height: _phoneHeight,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(46),
            border: Border.all(color: const Color(0xFF1E293B), width: 10),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withOpacity(0.55),
                blurRadius: 48,
                offset: const Offset(0, 26),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(36),
            child: ColoredBox(
              color: AppColors.background,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  padding: const EdgeInsets.only(top: 12),
                  viewPadding: const EdgeInsets.only(top: 12),
                  size: const Size(_phoneWidth, _phoneHeight),
                ),
                child: Stack(
                  children: <Widget>[
                    child,
                    Positioned(
                      top: 8,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          width: 104,
                          height: 22,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0B1220),
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
