import 'package:flutter_test/flutter_test.dart';
import 'package:sismedika_intern/main.dart';
import 'package:sismedika_intern/models/attendance_model.dart';

void main() {
  test('task availability requires valid same-day clock-in and clock-out', () {
    AttendanceRecord record({
      String status = 'Tepat Waktu',
      String date = '2026-12-01',
      String? clockIn = '08:00:00',
      String? clockOut = '17:00:00',
    }) {
      return AttendanceRecord(
        id: 1,
        attendanceDate: date,
        clockInTime: clockIn,
        clockOutTime: clockOut,
        status: status,
      );
    }

    expect(record().isValidForTaskOn('2026-12-01'), isTrue);
    expect(record(clockOut: null).isValidForTaskOn('2026-12-01'), isFalse);
    expect(record(clockIn: null).isValidForTaskOn('2026-12-01'), isFalse);
    expect(
      record(status: 'Izin').isValidForTaskOn('2026-12-01'),
      isFalse,
    );
    expect(
      record(clockOut: 'bad-time').isValidForTaskOn('2026-12-01'),
      isFalse,
    );
    expect(
      record(date: '2026-11-30').isValidForTaskOn('2026-12-01'),
      isFalse,
    );
  });

  testWidgets('SismedikaInternApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const SismedikaInternApp());
    expect(find.byType(SismedikaInternApp), findsOneWidget);
  });
}
