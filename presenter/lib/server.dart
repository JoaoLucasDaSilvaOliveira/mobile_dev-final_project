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
/// Gera um token aleatório por sessão, inicia o executável (no Android o
/// caminho vem do código nativo via MethodChannel; no desktop fica ao lado
/// do executável do app) e aguarda a porta na primeira linha do stdout.
/// Ao descartar o provider (ou em `ref.invalidate`), o processo é morto e o
/// stdin fechado — o que também encerra o servidor caso o kill falhe.
final serverProvider = FutureProvider<LocalServer>((ref) async {
  final random = Random.secure();
  final token = base64UrlEncode(List.generate(32, (_) => random.nextInt(256)));
  final executable = Platform.isAndroid
      ? await const MethodChannel('sala/servidor')
            .invokeMethod<String>('executavel')
      : File(Platform.resolvedExecutable).parent.uri
            .resolve('mockup-server')
            .toFilePath();
  final process = await Process.start(executable!, [token]);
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

/// Item do catálogo, espelho do JSON servido pelo mockup-server.
/// [imagem] é o caminho de um asset local do app.
class Produto {
  const Produto(this.imagem, this.nome, this.descricao);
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

  /// Busca o produto pelo [indice] linear do catálogo.
  /// Lança [HttpException] para qualquer status diferente de 200.
  Future<Produto> consultar(int indice) async {
    final url = Uri.http('127.0.0.1:$_port', '/produtos/$indice');
    final request = await _client.getUrl(url);
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_token');
    final response = await request.close();
    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}');
    }
    final body = await utf8.decoder.bind(response).join();
    final json = jsonDecode(body) as Map<String, dynamic>;
    return Produto(
      json['imagem'] as String,
      json['nome'] as String,
      json['descricao'] as String,
    );
  }
}
