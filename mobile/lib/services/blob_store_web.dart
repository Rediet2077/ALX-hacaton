import 'package:adera_mobile/services/blob_store.dart';

/// Browsers have no private file folder: use browser storage. It holds a few MB, so long recordings may not fit.
BlobStore create() => PrefsBlobStore();
