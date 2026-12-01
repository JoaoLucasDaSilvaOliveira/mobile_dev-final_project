/// Modelo de domínio da navegação pela sala e o estado da sessão.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'server.dart';

/// Direção de movimento e, ao mesmo tempo, identificação de cada expositor
/// (o expositor da frente, da direita...). A ordem dos valores é contrato:
/// define o índice no catálogo do servidor e a rotação do marcador no mapa.
enum Direcao {
  frente('Frente'),
  direita('Direita'),
  tras('Trás'),
  esquerda('Esquerda');

  const Direcao(this.rotulo);
  final String rotulo;
}

/// Quantidade de repartições (prateleiras) em cada expositor.
const reparticoesPorExpositor = 4;

/// Lugar exato onde o visitante está: qual expositor e qual repartição.
typedef Posicao = ({Direcao expositor, int reparticao});

/// Registro de um produto visto numa posição.
typedef Visita = ({Posicao posicao, Produto produto});

/// Estado imutável da sessão de navegação.
///
/// [atual] nulo significa que o visitante está no centro da sala.
/// [visitas] é o histórico, do mais recente para o mais antigo.
/// [consultando] bloqueia novos movimentos enquanto há requisição em curso.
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

  /// Diz se a seta [movimento] aponta para longe do expositor atual
  /// (o sentido oposto a ele), caso em que ela leva de volta ao centro.
  bool setaVoltaAoCentro(Direcao movimento) =>
      switch (atual?.posicao.expositor) {
        Direcao.frente => movimento == Direcao.tras,
        Direcao.direita => movimento == Direcao.esquerda,
        Direcao.tras => movimento == Direcao.frente,
        Direcao.esquerda => movimento == Direcao.direita,
        null => false,
      };

  /// Calcula para onde a seta [movimento] leva, ou `null` se bloqueada.
  ///
  /// Do centro, vai ao expositor daquela direção (repartição 0). Já num
  /// expositor, só as setas paralelas a ele andam entre repartições; as
  /// perpendiculares e os limites do expositor retornam `null`.
  Posicao? destinoPara(Direcao movimento) {
    final posicao = atual?.posicao;
    if (posicao == null) return (expositor: movimento, reparticao: 0);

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

/// Estado global da sessão; vive enquanto o app estiver aberto.
final salaProvider = NotifierProvider<Visitas, Sala>(Visitas.new);

/// Controlador das ações do visitante sobre a [Sala].
class Visitas extends Notifier<Sala> {
  @override
  Sala build() => const Sala();

  /// Volta ao centro preservando o histórico.
  void voltarAoCentro() {
    if (state.consultando) return;
    state = Sala(visitas: state.visitas);
  }

  /// Executa o movimento da seta [direcao]: volta ao centro, ignora se
  /// bloqueado, ou consulta o produto do destino e registra a visita.
  /// Em falha, mantém a posição anterior, mostra o erro e reinicia o servidor
  /// (via `invalidate`) para a próxima tentativa.
  Future<void> mover(Direcao direcao) async {
    if (state.consultando) return;
    if (state.setaVoltaAoCentro(direcao)) {
      voltarAoCentro();
      return;
    }
    final posicao = state.destinoPara(direcao);
    if (posicao == null) return;
    // Guarda o estado para restaurá-lo se a consulta falhar.
    final anterior = state;
    state = Sala(
      visitas: anterior.visitas,
      atual: anterior.atual,
      consultando: true,
    );
    try {
      final api = await ref.read(serverProvider.future);
      final produto = await api
          // Mesma fórmula de índice do catálogo no servidor Go.
          .consultar(
            posicao.reparticao * Direcao.values.length +
                posicao.expositor.index,
          )
          .timeout(const Duration(seconds: 5));
      // O notifier pode ter sido descartado durante o await.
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
