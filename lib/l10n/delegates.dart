import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_custom.dart' as date_symbol_data_custom;
import 'package:intl/date_symbols.dart' as intl;
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

/// Localization delegates scoped to BITree's supported locales (`en`, `zh`) so
/// Dart AOT tree-shaking drops unused Flutter material/cupertino locale tables.
const List<LocalizationsDelegate<dynamic>> bitreeLocalizationsDelegates = [
  AppLocalizations.delegate,
  _BitreeMaterialLocalizationsDelegate(),
  _BitreeCupertinoLocalizationsDelegate(),
  _BitreeWidgetsLocalizationsDelegate(),
];

bool _zhDateDataLoaded = false;

void _ensureZhDateData() {
  if (_zhDateDataLoaded) return;
  date_symbol_data_custom.initializeDateFormattingCustom(
    locale: 'zh',
    symbols: _zhDateSymbols,
    patterns: _zhDatePatterns,
  );
  _zhDateDataLoaded = true;
}

bool _isSupportedLocale(Locale locale) =>
    locale.languageCode == 'en' || locale.languageCode == 'zh';

class _BitreeMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _BitreeMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => _isSupportedLocale(locale);

  @override
  Future<MaterialLocalizations> load(Locale locale) {
    if (locale.languageCode != 'zh') {
      return SynchronousFuture<MaterialLocalizations>(
        const DefaultMaterialLocalizations(),
      );
    }
    _ensureZhDateData();
    return SynchronousFuture<MaterialLocalizations>(
      MaterialLocalizationZh(
        fullYearFormat: intl.DateFormat.y('zh'),
        compactDateFormat: intl.DateFormat.yMd('zh'),
        shortDateFormat: intl.DateFormat.yMMMd('zh'),
        mediumDateFormat: intl.DateFormat.MMMEd('zh'),
        longDateFormat: intl.DateFormat.yMMMMEEEEd('zh'),
        yearMonthFormat: intl.DateFormat.yMMMM('zh'),
        shortMonthDayFormat: intl.DateFormat.MMMd('zh'),
        decimalFormat: intl.NumberFormat.decimalPattern('en_US'),
        twoDigitZeroPaddedFormat: intl.NumberFormat('00', 'en_US'),
      ),
    );
  }

  @override
  bool shouldReload(_BitreeMaterialLocalizationsDelegate old) => false;
}

class _BitreeCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const _BitreeCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => _isSupportedLocale(locale);

  @override
  Future<CupertinoLocalizations> load(Locale locale) {
    if (locale.languageCode != 'zh') {
      return SynchronousFuture<CupertinoLocalizations>(
        const DefaultCupertinoLocalizations(),
      );
    }
    _ensureZhDateData();
    return SynchronousFuture<CupertinoLocalizations>(
      CupertinoLocalizationZh(
        fullYearFormat: intl.DateFormat.y('zh'),
        dayFormat: intl.DateFormat.d('zh'),
        weekdayFormat: intl.DateFormat.E('zh'),
        mediumDateFormat: intl.DateFormat.MMMEd('zh'),
        singleDigitHourFormat: intl.DateFormat('HH', 'zh'),
        singleDigitMinuteFormat: intl.DateFormat.m('zh'),
        doubleDigitMinuteFormat: intl.DateFormat('mm', 'zh'),
        singleDigitSecondFormat: intl.DateFormat.s('zh'),
        decimalFormat: intl.NumberFormat.decimalPattern('en_US'),
      ),
    );
  }

  @override
  bool shouldReload(_BitreeCupertinoLocalizationsDelegate old) => false;
}

class _BitreeWidgetsLocalizationsDelegate
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const _BitreeWidgetsLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => _isSupportedLocale(locale);

  @override
  Future<WidgetsLocalizations> load(Locale locale) {
    if (locale.languageCode != 'zh') {
      return SynchronousFuture<WidgetsLocalizations>(
        const DefaultWidgetsLocalizations(),
      );
    }
    return SynchronousFuture<WidgetsLocalizations>(
      const WidgetsLocalizationZh(),
    );
  }

  @override
  bool shouldReload(_BitreeWidgetsLocalizationsDelegate old) => false;
}

final _zhDateSymbols = intl.DateSymbols(
  NAME: 'zh',
  ERAS: const <String>['公元前', '公元'],
  ERANAMES: const <String>['公元前', '公元'],
  NARROWMONTHS: const <String>[
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    '10',
    '11',
    '12',
  ],
  STANDALONENARROWMONTHS: const <String>[
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    '10',
    '11',
    '12',
  ],
  MONTHS: const <String>[
    '一月',
    '二月',
    '三月',
    '四月',
    '五月',
    '六月',
    '七月',
    '八月',
    '九月',
    '十月',
    '十一月',
    '十二月',
  ],
  STANDALONEMONTHS: const <String>[
    '一月',
    '二月',
    '三月',
    '四月',
    '五月',
    '六月',
    '七月',
    '八月',
    '九月',
    '十月',
    '十一月',
    '十二月',
  ],
  SHORTMONTHS: const <String>[
    '1月',
    '2月',
    '3月',
    '4月',
    '5月',
    '6月',
    '7月',
    '8月',
    '9月',
    '10月',
    '11月',
    '12月',
  ],
  STANDALONESHORTMONTHS: const <String>[
    '1月',
    '2月',
    '3月',
    '4月',
    '5月',
    '6月',
    '7月',
    '8月',
    '9月',
    '10月',
    '11月',
    '12月',
  ],
  WEEKDAYS: const <String>['星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六'],
  STANDALONEWEEKDAYS: const <String>[
    '星期日',
    '星期一',
    '星期二',
    '星期三',
    '星期四',
    '星期五',
    '星期六',
  ],
  SHORTWEEKDAYS: const <String>['周日', '周一', '周二', '周三', '周四', '周五', '周六'],
  STANDALONESHORTWEEKDAYS: const <String>[
    '周日',
    '周一',
    '周二',
    '周三',
    '周四',
    '周五',
    '周六',
  ],
  NARROWWEEKDAYS: const <String>['日', '一', '二', '三', '四', '五', '六'],
  STANDALONENARROWWEEKDAYS: const <String>['日', '一', '二', '三', '四', '五', '六'],
  SHORTQUARTERS: const <String>['1季度', '2季度', '3季度', '4季度'],
  QUARTERS: const <String>['第一季度', '第二季度', '第三季度', '第四季度'],
  AMPMS: const <String>['上午', '下午'],
  DATEFORMATS: const <String>['y年M月d日EEEE', 'y年M月d日', 'y年M月d日', 'y/M/d'],
  TIMEFORMATS: const <String>[
    'zzzz HH:mm:ss',
    'z HH:mm:ss',
    'HH:mm:ss',
    'HH:mm',
  ],
  FIRSTDAYOFWEEK: 0,
  WEEKENDRANGE: const <int>[5, 6],
  FIRSTWEEKCUTOFFDAY: 6,
  DATETIMEFORMATS: const <String>['{1} {0}', '{1} {0}', '{1} {0}', '{1} {0}'],
);

const _zhDatePatterns = <String, String>{
  'd': 'd日',
  'E': 'ccc',
  'EEEE': 'cccc',
  'LLL': 'LLL',
  'LLLL': 'LLLL',
  'M': 'M月',
  'Md': 'M/d',
  'MEd': 'M/dEEE',
  'MMM': 'LLL',
  'MMMd': 'M月d日',
  'MMMEd': 'M月d日EEE',
  'MMMM': 'LLLL',
  'MMMMd': 'M月d日',
  'MMMMEEEEd': 'M月d日EEEE',
  'QQQ': 'QQQ',
  'QQQQ': 'QQQQ',
  'y': 'y年',
  'yM': 'y/M',
  'yMd': 'y/M/d',
  'yMEd': 'y/M/dEEE',
  'yMMM': 'y年M月',
  'yMMMd': 'y年M月d日',
  'yMMMEd': 'y年M月d日EEE',
  'yMMMM': 'y年M月',
  'yMMMMd': 'y年M月d日',
  'yMMMMEEEEd': 'y年M月d日EEEE',
  'yQQQ': 'y年第Q季度',
  'yQQQQ': 'y年第Q季度',
  'H': 'H时',
  'Hm': 'HH:mm',
  'Hms': 'HH:mm:ss',
  'j': 'H时',
  'jm': 'HH:mm',
  'jms': 'HH:mm:ss',
  'jmv': 'v HH:mm',
  'jmz': 'z HH:mm',
  'jz': 'zH时',
  'm': 'm',
  'ms': 'mm:ss',
  's': 's',
  'v': 'v',
  'z': 'z',
  'zzzz': 'zzzz',
  'ZZZZ': 'ZZZZ',
};
