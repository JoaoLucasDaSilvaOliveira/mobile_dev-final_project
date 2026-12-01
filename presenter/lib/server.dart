/// Ponte entre o app e o processo `mockup-server`: inicia o binário,
/// faz o handshake de porta e expõe um cliente HTTP autenticado.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ciclo de vida do servidor local, atrelado ao provider.
///
/// Gera um token aleatório por sessão, inicia o executável passando o token
/// e o arquivo SQLite do histórico, e aguarda a porta na primeira linha do
/// stdout.
/// Ao descartar o provider (ou em `ref.invalidate`), o processo é morto e o
/// stdin fechado — o que também encerra o servidor caso o kill falhe.
final serverProvider = FutureProvider<LocalServer>((ref) async {
  final random = Random.secure();
  final token = base64UrlEncode(List.generate(32, (_) => random.nextInt(256)));
  final (executable, banco) = Platform.isAndroid
      ? await _caminhosAndroid()
      : _caminhosDesktop();
  final process = await Process.start(executable, [token, banco]);
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
  void close() {
    client.close(force: true);
    unawaited(process.stdin.close().catchError((_) {}));
    process.kill();
  }

  // O provider pode ter sido descartado enquanto o processo subia.
  if (!ref.mounted) {
    close();
    throw StateError('Sessão encerrada.');
  }
  ref.onDispose(close);
  // Drena o stderr para o pipe não encher e travar o processo filho.
  unawaited(process.stderr.drain<void>());
  try {
    // Handshake: a primeira linha do stdout é a porta escolhida pelo SO.
    final ready = await process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .first
        .timeout(const Duration(seconds: 8));
    final port = int.parse(ready);
    if (port < 1 || port > 65535) throw const FormatException('Porta inválida');
    return LocalServer(client, token, port);
  } catch (_) {
    close();
    rethrow;
  }
});

/// No Android, o executável e o banco ficam em pastas do app que só o código
/// nativo conhece; a `MainActivity` as informa pelo MethodChannel.
Future<(String, String)> _caminhosAndroid() async {
  const canal = MethodChannel('sala/servidor');
  return (
    (await canal.invokeMethod<String>('executavel'))!,
    (await canal.invokeMethod<String>('banco'))!,
  );
}

/// No desktop, o executável acompanha o app e o banco segue o padrão XDG
/// (`~/.local/share/mapa-da-loja/historico.db`).
(String, String) _caminhosDesktop() {
  final env = Platform.environment;
  final dados = env['XDG_DATA_HOME'] ?? '${env['HOME']}/.local/share';
  final pasta = Directory('$dados/mapa-da-loja')..createSync(recursive: true);
  return (
    File(Platform.resolvedExecutable).parent.uri
        .resolve('mockup-server')
        .toFilePath(),
    '${pasta.path}/historico.db',
  );
}

/// Item do catálogo, espelho do JSON servido pelo mockup-server.
/// [imagem] é o caminho de um asset local do app.
class Produto {
  const Produto(this.imagem, this.nome, this.descricao);
  Produto.fromJson(Map<String, dynamic> json)
    : this(
        json['imagem'] as String,
        json['nome'] as String,
        json['descricao'] as String,
      );
  final String imagem;
  final String nome;
  final String descricao;
}

/// Cliente da API local já pronta para uso (porta e token conhecidos).
class LocalServer {
  LocalServer(this._client, this._token, this._port);
  final HttpClient _client;
  final String _token;
  final int _port;

  /// Faz uma requisição autenticada e devolve o JSON da resposta (ou `null`
  /// quando não há corpo, como no 204). Lança [HttpException] se o status
  /// não for 2xx.
  Future<Object?> requisitar(
    String metodo,
    String caminho, [
    Object? corpo,
  ]) async {
    final url = Uri.http('127.0.0.1:$_port', caminho);
    final request = await _client.openUrl(metodo, url);
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_token');
    if (corpo != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(corpo));
    }
    final response = await request.close();
    final body = await utf8.decoder.bind(response).join();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('HTTP ${response.statusCode}', uri: url);
    }
    return body.isEmpty ? null : jsonDecode(body);
  }
}
