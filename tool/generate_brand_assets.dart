import 'dart:io';

import 'package:image/image.dart' as img;

const _violet = (126, 74, 238);
const _lavender = (183, 107, 255);
const _navy = (12, 7, 29);

Future<void> main() async {
  final directory = Directory('assets/brand')..createSync(recursive: true);

  final logo = _transparentImage(512);
  _drawMark(logo, img.ColorRgba8(145, 84, 255, 255));
  await _save(directory, 'my_tasks_logo.png', logo);

  final launcher = _gradientBackground(1024);
  _drawMark(launcher, img.ColorRgba8(255, 255, 255, 255));
  await _save(directory, 'my_tasks_launcher.png', launcher);

  await _save(
    directory,
    'my_tasks_adaptive_background.png',
    _gradientBackground(1024),
  );

  final foreground = _transparentImage(1024);
  _drawMark(foreground, img.ColorRgba8(255, 255, 255, 255));
  await _save(directory, 'my_tasks_adaptive_foreground.png', foreground);

  final monochrome = _transparentImage(1024);
  _drawMark(monochrome, img.ColorRgba8(255, 255, 255, 255));
  await _save(directory, 'my_tasks_adaptive_monochrome.png', monochrome);

  final splash = _transparentImage(768);
  _drawMark(splash, img.ColorRgba8(167, 107, 255, 255));
  await _save(directory, 'my_tasks_splash.png', splash);

  final wordmark = _transparentImage(800, height: 320);
  img.drawString(
    wordmark,
    'My Tasks',
    font: img.arial48,
    color: img.ColorRgba8(245, 239, 255, 255),
  );
  await _save(directory, 'my_tasks_wordmark.png', wordmark);
}

img.Image _transparentImage(int width, {int? height}) {
  final image = img.Image(
    width: width,
    height: height ?? width,
    numChannels: 4,
  );
  image.clear(img.ColorRgba8(0, 0, 0, 0));
  return image;
}

img.Image _gradientBackground(int size) {
  final image = img.Image(width: size, height: size, numChannels: 4);
  for (final pixel in image) {
    final amount = ((pixel.x + pixel.y) / (2 * (size - 1))).clamp(0.0, 1.0);
    final isFirstHalf = amount < .55;
    final start = isFirstHalf ? _navy : _violet;
    final end = isFirstHalf ? _violet : _lavender;
    final localAmount = isFirstHalf ? amount / .55 : (amount - .55) / .45;
    pixel
      ..r = _mix(start.$1, end.$1, localAmount)
      ..g = _mix(start.$2, end.$2, localAmount)
      ..b = _mix(start.$3, end.$3, localAmount)
      ..a = 255;
  }
  return image;
}

int _mix(int start, int end, double amount) =>
    (start + (end - start) * amount).round().clamp(0, 255).toInt();

void _drawMark(img.Image image, img.Color color) {
  final scale = image.width / 1024;
  int px(int value) => (value * scale).round();

  void stroke(int x1, int y1, int x2, int y2, int width) {
    final radius = px(width) ~/ 2;
    img.drawLine(
      image,
      x1: px(x1),
      y1: px(y1),
      x2: px(x2),
      y2: px(y2),
      color: color,
      thickness: px(width),
    );
    img.fillCircle(
      image,
      x: px(x1),
      y: px(y1),
      radius: radius,
      color: color,
      antialias: true,
    );
    img.fillCircle(
      image,
      x: px(x2),
      y: px(y2),
      radius: radius,
      color: color,
      antialias: true,
    );
  }

  for (final y in [340, 512, 684]) {
    img.fillCircle(
      image,
      x: px(190),
      y: px(y),
      radius: px(18),
      color: color,
      antialias: true,
    );
  }
  stroke(270, 340, 475, 340, 32);
  stroke(270, 512, 475, 512, 32);
  stroke(270, 684, 475, 684, 32);
  stroke(570, 548, 662, 648, 88);
  stroke(662, 648, 900, 370, 88);
}

Future<void> _save(Directory directory, String name, img.Image image) =>
    File('${directory.path}${Platform.pathSeparator}$name')
        .writeAsBytes(img.encodePng(image));
