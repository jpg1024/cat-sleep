import 'package:flutter_test/flutter_test.dart';
import 'package:cat_sleep/services/workday_service.dart';

/// 校验 2027 内置数据与国务院办公厅 2026-11-05 通知一致
void main() {
  group('holidays2027 与官方通知一致', () {
    Map<String, String> entry(String date) => WorkdayService.holidays2027[date]!;

    test('放假天数与日期范围正确', () {
      final ranges = {
        '元旦': ['2027-01-01', '2027-01-02', '2027-01-03'],
        '春节': [
          for (int d = 5; d <= 13; d++) '2027-02-${d.toString().padLeft(2, '0')}',
        ],
        '清明': ['2027-04-03', '2027-04-04', '2027-04-05'],
        '劳动节': [
          for (int d = 1; d <= 5; d++) '2027-05-0$d',
        ],
        '端午': ['2027-06-09'],
        '中秋': ['2027-09-15'],
        '国庆': [
          for (int d = 1; d <= 7; d++) '2027-10-0$d',
        ],
      };
      for (final range in ranges.entries) {
        for (final date in range.value) {
          expect(entry(date)['type'], 'holiday', reason: '$date 应为${range.key}假期');
          expect(entry(date)['name'], range.key);
        }
      }
      final holidayCount =
          WorkdayService.holidays2027.values.where((e) => e['type'] == 'holiday').length;
      expect(holidayCount, 3 + 9 + 3 + 5 + 1 + 1 + 7);
    });

    test('调休上班日期正确且均落在周末', () {
      const makeupDays = ['2027-01-31', '2027-02-14', '2027-05-08', '2027-09-26', '2027-10-09'];
      final workdayEntries =
          WorkdayService.holidays2027.entries.where((e) => e.value['type'] == 'workday');
      expect(workdayEntries.map((e) => e.key).toSet(), makeupDays.toSet());
      for (final date in makeupDays) {
        expect(entry(date)['name'], '班');
        final d = DateTime.parse(date);
        expect(d.weekday >= DateTime.saturday, isTrue, reason: '$date 调休应为周末');
      }
    });

    test('通知中的星期几标注与公历一致', () {
      // 元旦1/1周五、春节2/5周五、清明4/3周六、劳动节5/1周六、
      // 端午6/9周三、中秋9/15周三、国庆10/1周五
      expect(DateTime(2027, 1, 1).weekday, DateTime.friday);
      expect(DateTime(2027, 2, 5).weekday, DateTime.friday);
      expect(DateTime(2027, 4, 3).weekday, DateTime.saturday);
      expect(DateTime(2027, 5, 1).weekday, DateTime.saturday);
      expect(DateTime(2027, 6, 9).weekday, DateTime.wednesday);
      expect(DateTime(2027, 9, 15).weekday, DateTime.wednesday);
      expect(DateTime(2027, 10, 1).weekday, DateTime.friday);
    });

    test('builtinHolidayYears 同时包含 2026 与 2027', () {
      expect(WorkdayService.builtinHolidayYears, contains(WorkdayService.holidays2026));
      expect(WorkdayService.builtinHolidayYears, contains(WorkdayService.holidays2027));
    });
  });
}
