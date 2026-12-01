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

/// Converte a posição no índice linear do catálogo do servidor
/// (`reparticao * 4 + expositor`) e vice-versa.
int indiceDe(Posicao p) =>
    p.reparticao * Direcao.values.length + p.expositor.index;
Posicao posicaoDe(int indice) => (
  expositor: Direcao.values[indice % Direcao.values.length],
  reparticao: indice ~/ Direcao.values.length,
);

/// Registro persistido de um produto visto numa posição.
class Visita {
  const Visita({
    required this.id,
    required this.posicao,
    required this.produto,
    this.favorita = false,
  });
  Visita.fromJson(Map<String, dynamic> json)
    : this(
        id: json['id'] as int,
        posicao: posicaoDe(json['indice'] as int),
        produto: Produto.fromJson(json['produto'] as Map<String, dynamic>),
        favorita: json['favorita'] as bool,
      );

  /// Chave no banco do servidor, usada para atualizar e remover.
  final int id;
  final Posicao posicao;
  final Produto produto;
  final bool favorita;
}

/// Estado imutável da sessão de navegação.
///
/// [atual] nulo significa que o visitante está no centro da sala.
/// [visitas] espelha o histórico persistido no servidor, do mais recente
/// para o mais antigo.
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
  /// Do centro, vai ao expositor daquela direção (repartição 1). Já num
  /// expositor, só as setas paralelas a ele andam entre repartições; as
  /// perpendiculares e os limites do expositor retornam `null`.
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

/// Estado global da sessão; vive enquanto o app estiver aberto.
final salaProvider = NotifierProvider<Visitas, Sala>(Visitas.new);

/// Controlador das ações do visitante sobre a [Sala] e do CRUD do histórico.
class Visitas extends Notifier<Sala> {
  @override
  Sala build() {
    // Sempre que o servidor (re)inicia, recarrega o histórico salvo.
    ref.listen(serverProvider, (_, servidor) {
      if (servidor case AsyncData(:final value)) _carregar(value);
    }, fireImmediately: true);
    return const Sala();
  }

  Future<void> _carregar(LocalServer api) async {
    try {
      final json = await api.requisitar('GET', '/visitas') as List;
      if (!ref.mounted) return;
      _comVisitas([
        for (final v in json) Visita.fromJson(v as Map<String, dynamic>),
      ]);
    } catch (_) {
      // Sem o histórico prévio o app continua utilizável; a próxima
      // reinicialização do servidor tenta de novo.
    }
  }

  /// Troca só a lista do histórico, preservando o restante do estado.
  void _comVisitas(List<Visita> visitas) => state = Sala(
    visitas: visitas,
    atual: state.atual,
    consultando: state.consultando,
    erro: state.erro,
  );

  /// Volta ao centro preservando o histórico.
  void voltarAoCentro() {
    if (state.consultando) return;
    state = Sala(visitas: state.visitas);
  }

  /// Executa o movimento da seta [direcao]: volta ao centro, ignora se
  /// bloqueado, ou registra a visita no servidor, que devolve o produto.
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
    // Guarda a posição para restaurá-la se a consulta falhar.
    final anterior = state.atual;
    state = Sala(visitas: state.visitas, atual: anterior, consultando: true);
    try {
      final api = await ref.read(serverProvider.future);
      final json = await api
          .requisitar('POST', '/visitas', {'indice': indiceDe(posicao)})
          .timeout(const Duration(seconds: 5));
      // O notifier pode ter sido descartado durante o await.
      if (!ref.mounted) return;
      final visita = Visita.fromJson(json! as Map<String, dynamic>);
      state = Sala(atual: visita, visitas: [visita, ...state.visitas]);
    } catch (_) {
      if (!ref.mounted) return;
      state = Sala(
        visitas: state.visitas,
        atual: anterior,
        erro: 'Falha na consulta. Toque na seta para tentar novamente.',
      );
      ref.invalidate(serverProvider);
    }
  }

  /// Marca ou desmarca a [visita] como favorita (o "U" do CRUD).
  Future<void> alternarFavorita(Visita visita) async {
    final api = await ref.read(serverProvider.future);
    final json = await api.requisitar('PATCH', '/visitas/${visita.id}', {
      'favorita': !visita.favorita,
    });
    if (!ref.mounted) return;
    final atualizada = Visita.fromJson(json! as Map<String, dynamic>);
    _comVisitas([
      for (final v in state.visitas) v.id == visita.id ? atualizada : v,
    ]);
  }

  /// Apaga uma visita do histórico.
  Future<void> remover(Visita visita) async {
    final api = await ref.read(serverProvider.future);
    await api.requisitar('DELETE', '/visitas/${visita.id}');
    if (!ref.mounted) return;
    _comVisitas([
      for (final v in state.visitas)
        if (v.id != visita.id) v,
    ]);
  }

  /// Apaga todo o histórico.
  Future<void> limparHistorico() async {
    final api = await ref.read(serverProvider.future);
    await api.requisitar('DELETE', '/visitas');
    if (!ref.mounted) return;
    _comVisitas(const []);
  }
}
