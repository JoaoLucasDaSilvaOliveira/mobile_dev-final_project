import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'server.dart';

enum Direcao {
  frente('Frente'),
  direita('Direita'),
  tras('Trás'),
  esquerda('Esquerda');

  const Direcao(this.rotulo);
  final String rotulo;
}

const reparticoesPorExpositor = 4;
typedef Posicao = ({Direcao expositor, int reparticao});
typedef Visita = ({Posicao posicao, Produto produto});

class Sala {
  const Sala({
    this.visitas = const [],
    this.atual,
    this.consultando = false,
    this.erro,
  });
  final List<Visita> visitas;
  final bool consultando;
  final String? erro;
  final Visita? atual;

  bool setaVoltaAoCentro(Direcao movimento) =>
      switch (atual?.posicao.expositor) {
        Direcao.frente => movimento == Direcao.tras,
        Direcao.direita => movimento == Direcao.esquerda,
        Direcao.tras => movimento == Direcao.frente,
        Direcao.esquerda => movimento == Direcao.direita,
        null => false,
      };

  Posicao? destinoPara(Direcao movimento) {
    final posicao = atual?.posicao;
    if (posicao == null) return (expositor: movimento, reparticao: 1);

    final vertical =
        posicao.expositor == Direcao.direita ||
        posicao.expositor == Direcao.esquerda;
    final passo = switch (movimento) {
      Direcao.frente when vertical => -1,
      Direcao.tras when vertical => 1,
      Direcao.esquerda when !vertical => -1,
      Direcao.direita when !vertical => 1,
      _ => 0,
    };
    final reparticao = posicao.reparticao + passo;
    if (passo == 0 || reparticao < 0 || reparticao >= reparticoesPorExpositor) {
      return null;
    }
    return (expositor: posicao.expositor, reparticao: reparticao);
  }
}

final salaProvider = NotifierProvider<Visitas, Sala>(Visitas.new);

class Visitas extends Notifier<Sala> {
  @override
  Sala build() => const Sala();

  void voltarAoCentro() {
    if (state.consultando) return;
    state = Sala(visitas: state.visitas);
  }

  Future<void> mover(Direcao direcao) async {
    if (state.consultando) return;
    if (state.setaVoltaAoCentro(direcao)) {
      voltarAoCentro();
      return;
    }
    final posicao = state.destinoPara(direcao);
    if (posicao == null) return;
    final anterior = state;
    state = Sala(
      visitas: anterior.visitas,
      atual: anterior.atual,
      consultando: true,
    );
    try {
      final api = await ref.read(serverProvider.future);
      final produto = await api
          .consultar(
            posicao.reparticao * Direcao.values.length +
                posicao.expositor.index,
          )
          .timeout(const Duration(seconds: 5));
      if (!ref.mounted) return;
      final visita = (posicao: posicao, produto: produto);
      state = Sala(atual: visita, visitas: [visita, ...anterior.visitas]);
    } catch (_) {
      if (!ref.mounted) return;
      state = Sala(
        visitas: anterior.visitas,
        atual: anterior.atual,
        erro: 'Falha na consulta. Toque na seta para tentar novamente.',
      );
      ref.invalidate(serverProvider);
    }
  }
}
