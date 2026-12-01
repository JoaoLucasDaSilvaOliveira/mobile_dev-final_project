import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'mapa.dart';
import 'painel_produto.dart';
import 'server.dart';
import 'visitas.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Fotos dos produtos · Flutter Gallery',
    ], await rootBundle.loadString('assets/produtos/LICENCA.txt'));
  });
  runApp(const ProviderScope(child: Presenter()));
}

final router = GoRouter(
  routes: [
    ShellRoute(
      builder: (context, state, child) {
        final historico = state.uri.path == '/historico';
        return Scaffold(
          body: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 510),
                child: child,
              ),
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: historico ? 1 : 0,
            onDestinationSelected: (i) =>
                context.go(i == 0 ? '/' : '/historico'),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.explore_outlined),
                label: 'Navegação',
              ),
              NavigationDestination(
                icon: Icon(Icons.history),
                label: 'Histórico',
              ),
            ],
          ),
        );
      },
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Navegacao()),
        GoRoute(path: '/historico', builder: (_, _) => const Historico()),
      ],
    ),
  ],
);

class Presenter extends StatelessWidget {
  const Presenter({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Mapa da loja',
    debugShowCheckedModeBanner: false,
    routerConfig: router,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff286b60)),
      scaffoldBackgroundColor: const Color(0xfff7f8f4),
    ),
  );
}

class Navegacao extends ConsumerWidget {
  const Navegacao({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final api = ref.watch(serverProvider);
    final sala = ref.watch(salaProvider);
    final destino = sala.atual?.posicao;
    final pronto = api.hasValue && !api.isLoading && !sala.consultando;
    Widget seta(Direcao d, IconData icon) {
      final voltaAoCentro = sala.setaVoltaAoCentro(d);
      final bloqueada = !voltaAoCentro && sala.destinoPara(d) == null;
      final habilitada = voltaAoCentro
          ? !sala.consultando
          : pronto && !bloqueada;
      return IconButton.filledTonal(
        tooltip: voltaAoCentro ? 'Voltar ao centro' : d.rotulo,
        onPressed: habilitada
            ? () => ref.read(salaProvider.notifier).mover(d)
            : null,
        style: IconButton.styleFrom(
          minimumSize: const Size(54, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          backgroundColor: const Color(0xffe0ebec),
          disabledBackgroundColor: bloqueada
              ? const Color(0xffa5b5b2)
              : const Color(0xffdce1de),
          disabledForegroundColor: const Color(0xff475953),
        ),
        icon: Icon(icon),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const _Titulo('Mapa da loja'),
        Text(switch (destino?.expositor) {
          null => 'Você está no centro da sala.',
          Direcao.frente => 'Você está no expositor da frente.',
          Direcao.direita => 'Você está no expositor da direita.',
          Direcao.tras => 'Você está no expositor de trás.',
          Direcao.esquerda => 'Você está no expositor da esquerda.',
        }),
        const SizedBox(height: 20),
        Mapa(destino: destino),
        const SizedBox(height: 12),
        Center(child: seta(Direcao.frente, Icons.arrow_upward)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            seta(Direcao.esquerda, Icons.arrow_back),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'Voltar ao centro',
              onPressed: destino != null && !sala.consultando
                  ? () => ref.read(salaProvider.notifier).voltarAoCentro()
                  : null,
              icon: const Icon(Icons.center_focus_strong),
            ),
            const SizedBox(width: 8),
            seta(Direcao.direita, Icons.arrow_forward),
          ],
        ),
        Center(child: seta(Direcao.tras, Icons.arrow_downward)),
        if (destino != null)
          Text(
            'Repartição ${destino.reparticao + 1} de $reparticoesPorExpositor',
          ),
        const SizedBox(height: 14),
        PainelProduto(
          produto: sala.atual?.produto,
          carregando: sala.consultando,
        ),
        if (api.hasError) ...[
          const Text(
            'O servidor local não iniciou.',
            textAlign: TextAlign.center,
          ),
          TextButton(
            onPressed: () => ref.invalidate(serverProvider),
            child: const Text('Tentar novamente'),
          ),
        ] else if (sala.erro != null)
          Text(sala.erro!, textAlign: TextAlign.center),
      ],
    );
  }
}

class Historico extends ConsumerWidget {
  const Historico({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visitas = ref.watch(salaProvider).visitas;
    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: visitas.length + 1,
      itemBuilder: (context, i) {
        if (i > 0) return _ProdutoCard(visitas[i - 1]);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _Titulo('Histórico'),
            Text(switch (visitas.length) {
              0 => 'Nenhuma visita nesta sessão',
              1 => '1 visita nesta sessão',
              final n => '$n visitas nesta sessão',
            }),
            const SizedBox(height: 20),
            if (visitas.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(
                  child: Text(
                    'Os produtos aparecem aqui depois que você escolhe uma direção no mapa.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);
  final String texto;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      texto,
      style: Theme.of(context).textTheme.headlineLarge
          ?.copyWith(fontWeight: FontWeight.bold),
    ),
  );
}

class _ProdutoCard extends StatelessWidget {
  const _ProdutoCard(this.visita);
  final Visita visita;
  @override
  Widget build(BuildContext context) {
    final p = visita.produto;
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                p.imagem,
                width: 80,
                height: 80,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${visita.posicao.expositor.rotulo.toUpperCase()} · REPARTIÇÃO ${visita.posicao.reparticao + 1}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xff307268),
                    ),
                  ),
                  Text(
                    p.nome,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  Text(p.descricao),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
