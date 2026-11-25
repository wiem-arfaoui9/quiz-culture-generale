import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'session.dart';

/// Recharge l'écran quand une partie vient d'être terminée (scores, historique, classement à jour).
mixin SessionRefresh<T extends StatefulWidget> on State<T> {
  late final Session _refreshSession;
  int _seenVersion = 0;

  void onDataChanged();

  @override
  void initState() {
    super.initState();
    _refreshSession = context.read<Session>();
    _seenVersion = _refreshSession.dataVersion;
    _refreshSession.addListener(_onSessionChange);
  }

  void _onSessionChange() {
    if (_refreshSession.dataVersion != _seenVersion) {
      _seenVersion = _refreshSession.dataVersion;
      if (mounted) onDataChanged();
    }
  }

  @override
  void dispose() {
    _refreshSession.removeListener(_onSessionChange);
    super.dispose();
  }
}
