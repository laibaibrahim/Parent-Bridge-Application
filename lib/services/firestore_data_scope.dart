import 'package:flutter/material.dart';

class FirestoreDataScope extends InheritedNotifier<ValueNotifier<int>> {
  const FirestoreDataScope({
    required ValueNotifier<int> notifier,
    required super.child,
    super.key,
  }) : super(notifier: notifier);

  static void watch(BuildContext context) {
    context.dependOnInheritedWidgetOfExactType<FirestoreDataScope>();
  }
}
