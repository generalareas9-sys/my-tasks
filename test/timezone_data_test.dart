import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  test('timezone data includes IANA zones reported by Android devices', () {
    tz_data.initializeTimeZones();

    expect(tz.getLocation('Africa/Addis_Ababa').name, 'Africa/Addis_Ababa');
  });
}
