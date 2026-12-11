import '../../data/api/api_client.dart';
import '../../data/secure/token_store.dart';
import 'menu_repository.dart';

/// Trae la carta de la nube si cambio (RF-002-06, RF-002-07).
class MenuSync {
  MenuSync({required this.api, required this.tokens, required this.menu});

  final ApiClient api;
  final TokenStore tokens;
  final MenuRepository menu;

  /// Devuelve true si aplico una version nueva. Sin red no hace nada; los
  /// errores de autenticacion suben para que la sesion los maneje.
  Future<bool> sync() async {
    final token = await tokens.read();
    if (token == null) {
      return false;
    }
    try {
      final result = await api.menu(token, since: await menu.version());
      if (!result.changed) {
        return false;
      }
      await menu.apply(result);
      return true;
    } on ApiOffline {
      return false;
    }
  }
}
