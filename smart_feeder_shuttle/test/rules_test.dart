import 'package:flutter_test/flutter_test.dart';
import 'package:smart_feeder_shuttle/models.dart';
import 'package:smart_feeder_shuttle/services/db.dart';
import 'package:smart_feeder_shuttle/theme.dart';

void main() {
  test('wallet available excludes held credit', () {
    expect(Wallet(42, 12).available, 30);
  });

  test('trip ids are deterministic per route and departure', () {
    expect(Db.tripId('tandok_lrt', DateTime(2026, 12, 10, 8, 0)), 'tandok_lrt_20261210_0800');
  });

  test('money is shown in ringgit with two decimals', () {
    expect(rm(6), 'RM 6.00');
    expect(rm(1234.5), 'RM 1,234.50');
  });

  test('wrong charge and driver no-show reports are refund requests', () {
    Incident make(String c) => Incident(id: 'x', reporterId: 'u', reporterName: 'n', category: c, description: 'd', status: 'open', createdAt: DateTime(2026));
    expect(make('Wrong charge').isRefundRequest, isTrue);
    expect(make('Driver no-show').isRefundRequest, isTrue);
    expect(make('Safety').isRefundRequest, isFalse);
  });

  test('proposal base case: 15% commission minus 2% processing and RM250 overhead', () {
    const gross = 10 * 22 * 3 * 6.0;
    expect(gross * 0.15 - gross * 0.02 - 250, closeTo(264.80, 0.001));
  });
}
