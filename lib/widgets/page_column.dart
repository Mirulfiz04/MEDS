import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Widest the app ever gets: the phone layout. On a wider window (a browser)
/// the app sits in one centred column this wide and the background fills the
/// rest, so every page looks the same. Narrower windows are left untouched.
const double kPageColumnWidth = 480;

/// The signed-in website uses the whole window when it is wider than this.
const double kDesktopMinWidth = 1024;

/// How many signed-in shells are on screen. Only they have a desktop layout;
/// pages opened on top of one stay in the column.
final ValueNotifier<int> desktopShells = ValueNotifier(0);

@visibleForTesting
bool? debugWebsite;

/// Above the tab pages while they are laid out for a desktop-wide window.
class DesktopShell extends InheritedWidget {
  const DesktopShell({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesktopShell>() != null;

  @override
  bool updateShouldNotify(DesktopShell old) => false;
}

/// Route name of the pages that get [kWideColumnWidth] instead of the phone
/// column.
const String kSettingsRoute = 'settings';
const double kWideColumnWidth = 720;

/// What the page behind the column shows beside it: the gradient of the page on
/// top (see [PageBackdrop]), or the plain background when it has none.
final ValueNotifier<Gradient?> pageBackdrop = ValueNotifier(null);

/// A page background gradient that carries on past the column edges.
class PageBackdrop extends StatefulWidget {
  final Gradient gradient;
  final Widget child;
  const PageBackdrop({super.key, required this.gradient, required this.child});

  @override
  State<PageBackdrop> createState() => _PageBackdropState();
}

class _PageBackdropState extends State<PageBackdrop> {
  // Pages stack (sign in, then register on top); the top one shows.
  static final _shown = <_PageBackdropState>[];

  static void _sync() => WidgetsBinding.instance.addPostFrameCallback((_) =>
      pageBackdrop.value = _shown.isEmpty ? null : _shown.last.widget.gradient);

  @override
  void initState() {
    super.initState();
    _shown.add(this);
    _sync();
  }

  @override
  void didUpdateWidget(PageBackdrop old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _shown.remove(this);
    _sync();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      DecoratedBox(
          decoration: BoxDecoration(gradient: widget.gradient),
          child: widget.child);
}

/// [child] laid out as if the screen were the column.
Widget _inColumn(MediaQueryData media, Widget child,
        [double width = kPageColumnWidth]) =>
    Center(
      child: SizedBox(
        width: width,
        height: media.size.height,
        child: MediaQuery(
          data: media.copyWith(size: Size(width, media.size.height)),
          child: child,
        ),
      ),
    );

/// Keeps one part of a desktop-wide page in the phone column.
class ColumnBox extends StatelessWidget {
  final double width;
  final Widget child;
  const ColumnBox(
      {super.key, this.width = kPageColumnWidth, required this.child});

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return media.size.width <= width ? child : _inColumn(media, child, width);
  }
}

/// Every route but the first, while the navigator is desktop-wide: the usual
/// transition, with the page in the column.
class _ColumnTransitions extends PageTransitionsBuilder {
  final PageTransitionsBuilder inner;
  const _ColumnTransitions(this.inner);

  @override
  Duration get transitionDuration => inner.transitionDuration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      inner.delegatedTransition;

  @override
  Widget buildTransitions<T>(
      PageRoute<T> route,
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child) {
    if (!route.isFirst) {
      child = ValueListenableBuilder<Gradient?>(
        valueListenable: pageBackdrop,
        child: _inColumn(
            MediaQuery.of(context),
            child,
            route.settings.name == kSettingsRoute
                ? kWideColumnWidth
                : kPageColumnWidth),
        builder: (context, gradient, child) => DecoratedBox(
          decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              gradient: gradient),
          child: child,
        ),
      );
    }
    return inner.buildTransitions(
        route, context, animation, secondaryAnimation, child);
  }
}

ThemeData _desktopTheme(ThemeData theme) => theme.copyWith(
      pageTransitionsTheme: PageTransitionsTheme(builders: {
        for (final p in TargetPlatform.values)
          p: _ColumnTransitions(theme.pageTransitionsTheme.builders[p] ??
              const ZoomPageTransitionsBuilder()),
      }),
      // Dialogs and sheets keep their phone width.
      dialogTheme: theme.dialogTheme.copyWith(
          constraints:
              const BoxConstraints(minWidth: 280, maxWidth: kPageColumnWidth - 80)),
      bottomSheetTheme: theme.bottomSheetTheme.copyWith(
          constraints: const BoxConstraints(maxWidth: kPageColumnWidth)),
    );

/// Put around the app's navigator (`MaterialApp.builder`). Everything inside
/// also sees the column as the screen, so layouts pick their phone variant.
class PageColumn extends StatelessWidget {
  final Widget child;
  const PageColumn({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.size.width <= kPageColumnWidth) return child;
    return ListenableBuilder(
      listenable: Listenable.merge([pageBackdrop, desktopShells]),
      builder: (context, _) {
        if ((debugWebsite ?? kIsWeb) &&
            desktopShells.value > 0 &&
            media.size.width > kDesktopMinWidth) {
          return Theme(data: _desktopTheme(Theme.of(context)), child: child);
        }
        return DecoratedBox(
          decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              gradient: pageBackdrop.value),
          child: _inColumn(media, child),
        );
      },
    );
  }
}
