import 'package:flutter/foundation.dart';

class RefreshBus extends ChangeNotifier {
  void notifyChanged() => notifyListeners();
}
