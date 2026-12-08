// Draws every app icon from MedsLogoPainter, so the logo has one source.
// Run:  flutter test tool/brand_assets_test.dart
// Preview pictures too:  add --dart-define=PREVIEW_DIR=<folder>
// (Android vector files under res/drawable repeat the same paths by hand.)
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:meds_flutter_no_python/screens/app_opening.dart';
import 'package:meds_flutter_no_python/widgets/meds_loader.dart';
import 'package:meds_flutter_no_python/widgets/meds_logo.dart';

const _previewDir = String.fromEnvironment('PREVIEW_DIR');
const _purple = Color(0xFF6A5AE0);

Future<img.Image> _icon(int size, {bool rounded = true}) async {
  final recorder = ui.PictureRecorder();
  MedsLogoPainter(rounded: rounded)
      .paint(Canvas(recorder), Size.square(size.toDouble()));
  final image = await recorder.endRecording().toImage(size, size);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  return img.decodePng(png!.buffer.asUint8List())!;
}

void _save(String path, img.Image image) => File(path)
  ..createSync(recursive: true)
  ..writeAsBytesSync(img.encodePng(image));

void main() {
  testWidgets('write app icons', (tester) async {
    await tester.runAsync(() async {
      const res = 'android/app/src/main/res';
      for (final (density, size) in [
        ('mdpi', 48),
        ('hdpi', 72),
        ('xhdpi', 96),
        ('xxhdpi', 144),
        ('xxxhdpi', 192)
      ]) {
        _save('$res/mipmap-$density/ic_launcher.png', await _icon(size));
      }
      _save('web/favicon.png', await _icon(32));
      for (final size in [192, 512]) {
        _save('web/icons/Icon-$size.png', await _icon(size));
        _save('web/icons/Icon-maskable-$size.png',
            await _icon(size, rounded: false));
      }
      File('windows/runner/resources/app_icon.ico').writeAsBytesSync(
          img.IcoEncoder().encodeImages(
              [for (final s in [16, 32, 48, 64, 128, 256]) await _icon(s)]));
      // For the Mac: there is no ios/ folder yet. Apple rejects transparency.
      _save('docs/design/brand/ios-icon-1024.png',
          (await _icon(1024, rounded: false)).convert(numChannels: 3));
      _save('docs/design/brand/ios-launch-tile.png', await _icon(264));
    });
  });

  testWidgets('write previews', (tester) async {
    await tester.runAsync(() async {
      final sdk = Platform.environment['FLUTTER_ROOT']!;
      final font =
          File('$sdk/bin/cache/artifacts/material_fonts/Roboto-Medium.ttf');
      await (FontLoader('Roboto')
            ..addFont(
                Future.value(ByteData.sublistView(font.readAsBytesSync()))))
          .load();
    });
    tester.view
      ..physicalSize = const Size(720, 1280)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    Future<img.Image> shot() async {
      late img.Image out;
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 1);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        out = img.decodePng(png!.buffer.asUint8List())!;
      });
      return out;
    }

    img.Image strip(List<img.Image> frames) {
      final w = frames.first.width, h = frames.first.height;
      final out = img.Image(width: (w + 12) * frames.length - 12, height: h);
      img.fill(out, color: img.ColorRgb8(60, 66, 80));
      for (var i = 0; i < frames.length; i++) {
        img.compositeImage(out, frames[i], dstX: i * (w + 12));
      }
      return out;
    }

    Widget host(Widget child) => RepaintBoundary(
          key: key,
          child: DefaultTextStyle(
              style: const TextStyle(fontFamily: 'Roboto'), child: child),
        );

    await tester.pumpWidget(
        host(AppOpening(ready: Completer<Widget>().future)));
    final frames = <img.Image>[];
    var at = 0;
    for (final ms in [0, 600, 900, 1200, 1450, 2400]) {
      await tester.pump(Duration(milliseconds: ms - at));
      at = ms;
      frames.add(await shot());
    }
    _save('$_previewDir/opening-frames.png', strip(frames));
    await tester.pumpWidget(const SizedBox());

    Widget loaderAt(double size, double stroke) => SizedBox.square(
        dimension: size,
        child: MedsLoader(color: _purple, strokeWidth: stroke));
    await tester.pumpWidget(host(Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: AppOpening.background,
        child: Center(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            loaderAt(96, 4),
            const SizedBox(width: 32),
            loaderAt(36, 4),
            const SizedBox(width: 32),
            loaderAt(18, 2),
          ]),
        ),
      ),
    )));
    final loader = <img.Image>[];
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
      final s = await shot();
      loader.add(img.copyCrop(s,
          x: 0, y: s.height ~/ 2 - 80, width: s.width, height: 160));
    }
    _save('$_previewDir/loader-frames.png', strip(loader));
    await tester.pumpWidget(const SizedBox());

    await tester.runAsync(() async {
      final sheet = img.Image(width: 760, height: 240);
      img.fill(sheet, color: img.ColorRgb8(245, 247, 250));
      var x = 24;
      for (final (size, rounded) in [
        (192, true),
        (192, false),
        (96, true),
        (48, true),
        (32, true),
        (16, true)
      ]) {
        img.compositeImage(sheet, await _icon(size, rounded: rounded),
            dstX: x, dstY: 24);
        x += size + 24;
      }
      _save('$_previewDir/icons.png', sheet);
    });
  }, skip: _previewDir == '');
}
