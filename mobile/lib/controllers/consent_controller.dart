import 'package:adera_mobile/models/media.dart';
import 'package:adera_mobile/services/api.dart';

/// What she has shared, with whom, and the one-step stop. Nothing is shared unless she asks for it here or in a share dialog.
class ConsentController {
  Future<List<Consent>> shares() async {
    final h = await Api.instance.history();
    return (h['shares'] as List).map((e) => Consent.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<int> stopAll() => Api.instance.stopAccess();
  Future<List<dynamic>> providers() => Api.instance.providersAll();
}
