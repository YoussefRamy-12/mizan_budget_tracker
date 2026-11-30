import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'storage_persistence_status.dart';

Future<StoragePersistenceStatus> requestStoragePersistence() async {
  try {
    final navigator = web.window.navigator;
    if (!navigator.has('storage')) {
      return StoragePersistenceStatus.unsupported;
    }

    final storage = navigator.storage;
    if (!storage.has('persist')) {
      return StoragePersistenceStatus.unsupported;
    }

    final granted = await storage.persist().toDart;
    return granted.toDart
        ? StoragePersistenceStatus.granted
        : StoragePersistenceStatus.denied;
  } catch (_) {
    return StoragePersistenceStatus.error;
  }
}
