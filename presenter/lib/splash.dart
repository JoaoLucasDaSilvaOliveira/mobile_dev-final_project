/// Tela de abertura exibida enquanto o servidor local inicia.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'server.dart';

/// Mostra a marca do app até o servidor responder, com um tempo mínimo para
/// não piscar. Segue para o mapa mesmo se o servidor falhar: lá o erro é
/// exibido com a opção de tentar novamente.
class Splash extends ConsumerStatefulWidget {
  const Splash({super.key});
  @override
  ConsumerState<Splash> createState() => _SplashState();
}

class _SplashState extends ConsumerState<Splash> {
  @override
  void initState() {
    super.initState();
    Future.wait([
      ref.read(serverProvider.future).then((_) {}, onError: (_) {}),
      Future<void>.delayed(const Duration(milliseconds: 1200)),
    ]).then((_) {
      if (mounted) context.go('/');
    });
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.storefront_rounded, size: 88, color: cores.primary),
            const SizedBox(height: 16),
            Text(
              'Mapa da loja',
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.bold, color: cores.primary),
            ),
            const SizedBox(height: 32),
            const SizedBox.square(
              dimension: 28,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
          ],
        ),
      ),
    );
  }
}
