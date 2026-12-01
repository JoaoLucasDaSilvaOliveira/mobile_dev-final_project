import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  if (!ref.mounted) {
    close();
    throw StateError('Sessão encerrada.');
  }
  ref.onDispose(close);
  unawaited(process.stderr.drain<void>());
  try {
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

class Produto {
  const Produto(this.imagem, this.nome, this.descricao);
  final String imagem;
  final String nome;
  final String descricao;
}

class LocalServer {
  LocalServer(this._client, this._token, this._port);
  final HttpClient _client;
  final String _token;
  final int _port;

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
