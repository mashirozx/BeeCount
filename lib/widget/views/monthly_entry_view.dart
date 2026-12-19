import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../l10n/app_localizations.dart';
import '../../utils/currencies.dart';
import '../../utils/format_money.dart';
import 'widget_view_style.dart';

/// Four cached faces let the launcher switch modes without starting Flutter.
class MonthlyEntryView extends StatelessWidget {
  const MonthlyEntryView(
      {super.key,
      required this.l,
      required this.sparkles,
      required this.month,
      required this.amount,
      required this.currency,
      required this.income,
      required this.open,
      required this.dark,
      required this.color});

  // Off-screen rendering only paints one frame. Decode the home AI asset
  // before painting rather than waiting for an asynchronous SvgPicture build.
  static Future<PictureInfo> loadSparkles() => vg.loadPicture(
      const SvgAssetLoader('assets/icons/Sparkles.svg',
          packageName: 'beecount_ui'),
      null);

  final PictureInfo sparkles;
  final AppLocalizations l;
  final DateTime month;
  final double amount;
  final String currency;
  final bool income, open, dark;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ink = widgetTextPrimary(dark);
    final secondary = widgetTextSecondary(dark);
    Widget label(String text, double size, Color foreground) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text,
            maxLines: 1,
            style: TextStyle(
                fontSize: size,
                color: foreground,
                fontWeight: FontWeight.w500)));
    Widget option(bool isIncome) => Expanded(
            child: Row(children: [
          SizedBox(
              width: 20,
              child: income == isIncome
                  ? Icon(Icons.check, size: 14, color: ink)
                  : null),
          Expanded(
              child: label(
                  isIncome ? l.categoryIncome : l.categoryExpense, 12, ink)),
          const SizedBox(width: 8),
        ]));
    // Keep the header, two menu rows and button in sync with monthly_entry_widget.xml.
    return WidgetCardSurface(
        width: 155,
        height: 155,
        dark: dark,
        padding: EdgeInsets.zero,
        child: Stack(children: [
          Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                        height: 24,
                        child: Row(children: [
                          ColorFiltered(
                              colorFilter:
                                  ColorFilter.mode(ink, BlendMode.srcIn),
                              child: CustomPaint(
                                  size: const Size.square(14),
                                  painter: _SparklesPainter(sparkles))),
                          const SizedBox(width: 4),
                          Expanded(
                              flex: 3,
                              child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: label(
                                      DateFormat.yMMM(l.localeName)
                                          .format(month),
                                      11,
                                      ink))),
                          const SizedBox(width: 3),
                          Flexible(
                              flex: 2,
                              child: Align(
                                  alignment: Alignment.centerRight,
                                  child: label(
                                      income
                                          ? l.categoryIncome
                                          : l.categoryExpense,
                                      11,
                                      secondary))),
                          Icon(
                              open
                                  ? Icons.keyboard_arrow_up
                                  : Icons.keyboard_arrow_down,
                              color: secondary,
                              size: 14),
                        ])),
                    Expanded(
                        child: WidgetCardMoney(
                            amount:
                                '${getCurrencySymbol(currency)}${formatMoneyCompact(amount)}',
                            dark: dark,
                            fontSize: 29)),
                    Container(
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(13)),
                        child: label(
                            income
                                ? l.monthlyEntryIncome
                                : l.monthlyEntryExpense,
                            13,
                            widgetOnAccent(color))),
                  ])),
          if (open)
            Positioned(
                top: 35,
                right: 8,
                width: 72,
                height: 72,
                child: DecoratedBox(
                    decoration: BoxDecoration(
                        color: widgetCardBackground(dark),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: widgetDivider(dark)),
                        boxShadow: const [
                          BoxShadow(
                              color: Color(0x33000000),
                              blurRadius: 10,
                              offset: Offset(0, 3))
                        ]),
                    child: Column(children: [
                      option(false),
                      Container(height: 1, color: widgetDivider(dark)),
                      option(true)
                    ]))),
        ]));
  }
}

class _SparklesPainter extends CustomPainter {
  const _SparklesPainter(this.icon);
  final PictureInfo icon;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / icon.size.width, size.height / icon.size.height);
    canvas.drawPicture(icon.picture);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SparklesPainter oldDelegate) => oldDelegate.icon != icon;
}
