import 'package:flutter/foundation.dart';
import 'package:adera_mobile/models/media.dart';
import 'package:adera_mobile/services/api.dart';

/// The Evidence Vault: the list with its filter, and what can be done with one audio item.
class EvidenceController extends ChangeNotifier {
  String filter = 'all'; // all | image | document | audio
  List<VaultItem> items = [];
  bool loading = false;
  bool failed = false;

  Future<void> load() async {
    loading = true;
    failed = false;
    notifyListeners();
    try {
      items = (await Api.instance.vault(filter)).map((e) => VaultItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    } catch (_) {
      failed = true;
    }
    loading = false;
    notifyListeners();
  }

  Future<void> setFilter(String f) async {
    filter = f;
    await load();
  }
}

class AudioEvidenceController {
  Future<AudioEvidence> get(int id) async => AudioEvidence.fromJson(await Api.instance.audioEvidence(id));
  Future<AudioEvidence> edit(int id, {String? title, String? notes}) async =>
      AudioEvidence.fromJson(await Api.instance.editAudioEvidence(id, title: title, notes: notes));
  Future<bool> verify(int id) async => (await Api.instance.verifyAudioEvidence(id))['unchanged'] == true;
  Future<void> delete(int id) => Api.instance.deleteAudioEvidence(id);
  Future<String> share(int id, int providerId) => Api.instance.shareAudioEvidence(id, providerId);
}
