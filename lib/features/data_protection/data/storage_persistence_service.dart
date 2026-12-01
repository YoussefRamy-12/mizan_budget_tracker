import 'storage_persistence_status.dart';
import 'storage_persistence_stub.dart'
    if (dart.library.js_interop) 'storage_persistence_web.dart' as platform;

export 'storage_persistence_status.dart';

Future<StoragePersistenceStatus> requestStoragePersistence() {
  return platform.requestStoragePersistence();
}
