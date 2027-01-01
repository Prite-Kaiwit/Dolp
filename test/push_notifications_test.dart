import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moor_market/state/push_notifications.dart';

void main() {
  test(
    'refresh replaces only this installation and disabling removes it',
    () async {
      final db = FakeFirebaseFirestore();
      final devices = DeviceRegistry(db, 'a', 'device');
      await devices.save('first');
      await DeviceRegistry(db, 'a', 'other').save('other');
      await devices.save('refreshed');
      final collection = db.collection('social/a/devices');
      expect((await collection.get()).size, 2);
      expect((await collection.doc('device').get()).get('token'), 'refreshed');
      await devices.remove();
      expect((await collection.get()).docs.single.id, 'other');
      expect((await db.collection('social/b/devices').get()).size, 0);
    },
  );
}
