import 'package:our_money/services/pending_photo_store.dart';

/// On the web: memory (a photo not uploaded before the tab closes is lost).
PendingPhotoStore createPendingPhotoStore() => MemoryPendingPhotoStore();
