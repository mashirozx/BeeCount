import 'package:beecount/styles/header_skins/skin_frame_pacing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('帧率档位无重复，支持非标准上限与无效刷新率回退', () {
    expect(skinFrameRates(59.94), [15, 24, 30, 60]);
    expect(skinFrameRates(80), [15, 24, 30, 60, 80]);
    expect(skinFrameRates(90), [15, 24, 30, 60, 90]);
    expect(skinFrameRates(119.88), [15, 24, 30, 60, 90, 120]);
    expect(skinFrameRates(144), [15, 24, 30, 60, 90, 144]);
    expect(skinFrameRates(12), [12]);
    expect(skinFrameRates(double.nan), [15, 24, 30, 60]);
    expect(resolveSkinFps(120, skinFrameRates(80)), 80);
    expect(resolveSkinFps(10, skinFrameRates(80)), 15);
  });

  for (final fps in [15, 24, 60]) {
    test('60 Hz 屏幕上每秒接受 $fps 拍', () {
      final pacer = FramePacer();
      final accepted = [
        for (var i = 0; i < 60; i++)
          if (pacer.shouldPaint(
              Duration(microseconds: (i * 1000000 / 60).round()),
              fps: fps))
            i,
      ];
      expect(accepted.length, fps);
      if (fps == 24) {
        expect({
          for (var i = 1; i < accepted.length; i++)
            accepted[i] - accepted[i - 1],
        }, {
          2,
          3
        });
      }
    });
  }

  test('同档同槽去重，换档下一拍生效，各实例互不干扰', () {
    final first = FramePacer(), second = FramePacer();
    expect(first.shouldPaint(Duration.zero, fps: 15), isTrue);
    expect(first.shouldPaint(Duration.zero, fps: 15), isFalse);
    expect(first.shouldPaint(Duration.zero, fps: 24), isTrue);
    expect(first.shouldPaint(Duration.zero, fps: 24), isFalse);
    expect(second.shouldPaint(Duration.zero, fps: 24), isTrue);
  });
}
