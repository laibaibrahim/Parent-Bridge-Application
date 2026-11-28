import 'package:flutter/material.dart';

import '../../services/firestore_service.dart';
import '../../services/mock_data_service.dart';

class FirestoreStatusPanel extends StatelessWidget {
  const FirestoreStatusPanel({required this.collection, super.key});

  final String collection;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: MockDataService.dataUpdates,
      builder: (context, revision, child) {
        final status = FirestoreService.instance.statusFor(collection);
        if (status == FirestoreCollectionStatus.ready) {
          return const SizedBox.shrink();
        }
        final isError = status == FirestoreCollectionStatus.error;
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                if (!isError)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  const Icon(Icons.cloud_off_outlined, color: Colors.red),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isError
                        ? 'Could not load cloud data. Cached data is still available.'
                        : 'Loading cloud data...',
                  ),
                ),
                if (isError)
                  TextButton(
                    onPressed: FirestoreService.instance.retry,
                    child: const Text('Retry'),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
