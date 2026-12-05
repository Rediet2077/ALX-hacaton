import 'package:adera_mobile/services/api.dart';

/// Sign-in state. The session lives in memory only; closing the app signs her out.
class UserController {
  bool get signedIn => Api.instance.signedIn;
  void signOut() => Api.instance.signOut();
  Future<void> deleteAccount() => Api.instance.deleteCase();
}
