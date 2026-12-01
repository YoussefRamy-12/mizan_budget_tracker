import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'data_sources/budget_storage_data_source.dart';

Stream<int> listenForStorageChanges() {
  final controller = StreamController<int>();
  final listener = ((web.Event event) {
    final storageEvent = event as web.StorageEvent;
    if (storageEvent.key ==
        SharedPreferencesBudgetDataSource.browserStorageKey) {
      controller.add(DateTime.now().microsecondsSinceEpoch);
    }
  }).toJS;

  web.window.addEventListener('storage', listener);
  controller.onCancel = () {
    web.window.removeEventListener('storage', listener);
  };
  return controller.stream;
}
