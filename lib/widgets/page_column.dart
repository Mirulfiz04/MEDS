import 'package:flutter/material.dart';

/// Widest the app ever gets: the phone layout. On a wider window (a browser)
/// the app sits in one centred column this wide and the background fills the
/// rest, so every page looks the same. Narrower windows are left untouched.
const double kPageColumnWidth = 480;

/// Put around the app's navigator (`MaterialApp.builder`). Everything inside
/// also sees the column as the screen, so layouts pick their phone variant.
class PageColumn extends StatelessWidget {
  final Widget child;
  const PageColumn({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.size.width <= kPageColumnWidth) return child;
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Center(
        child: SizedBox(
          width: kPageColumnWidth,
          height: media.size.height,
          child: MediaQuery(
            data: media.copyWith(size: Size(kPageColumnWidth, media.size.height)),
            child: child,
          ),
        ),
      ),
    );
  }
}
