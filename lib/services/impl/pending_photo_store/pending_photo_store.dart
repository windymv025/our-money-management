/// `createPendingPhotoStore()` makes the `PendingPhotoStore` of this
/// platform: files in the app folder outside the web, memory on the web.
library;

export 'pending_photo_store_file.dart'
    if (dart.library.js_interop) 'pending_photo_store_web.dart';
