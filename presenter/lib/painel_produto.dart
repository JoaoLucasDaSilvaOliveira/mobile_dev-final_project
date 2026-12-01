/// Cartão com foto, nome e descrição do produto da posição atual.
library;

import 'package:flutter/material.dart';

import 'server.dart';

const _fundoFoto = Color(0xffe9efea);
const _silhueta = Color(0xffc6d4ce);

/// Exibe três estados: vazio (no centro, com placeholders), carregando
/// (skeleton pulsante anunciado a leitores de tela) e produto carregado.
class PainelProduto extends StatelessWidget {
  const PainelProduto({
    super.key,
    required this.produto,
    required this.carregando,
  });
  final Produto? produto;
  final bool carregando;

  @override
  Widget build(BuildContext context) {
    final p = produto;
    const fotoVazia = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.image_outlined, size: 38, color: Color(0xff657f74)),
        SizedBox(height: 6),
        Text('Imagem do produto', style: TextStyle(color: Color(0xff50685e))),
      ],
    );
    final conteudo = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 350 / 158,
          child: ColoredBox(
            color: carregando ? _silhueta : _fundoFoto,
            child: carregando
                ? null
                : p == null
                ? fotoVazia
                : Image.asset(
                    p.imagem,
                    fit: BoxFit.cover,
                    semanticLabel: p.nome,
                    errorBuilder: (_, _, _) => const Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        semanticLabel: 'Imagem indisponível',
                      ),
                    ),
                  ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: carregando
                ? const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 3),
                      _Linha(0.56, 16),
                      SizedBox(height: 10),
                      _Linha(0.86, 11),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p?.nome ?? 'Nome do produto',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: p == null
                              ? const Color(0xff52685e)
                              : const Color(0xff182b30),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        p?.descricao ??
                            'Escolha uma direção para ver a descrição.',
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: Colors.white,
      elevation: 0,
      child: carregando
          ? Semantics(
              label: 'Carregando produto',
              liveRegion: true,
              child: MediaQuery.disableAnimationsOf(context)
                  ? conteudo
                  : _Pulso(child: conteudo),
            )
          : conteudo,
    );
  }
}

/// Barra de skeleton ocupando a fração [fracao] da largura disponível.
class _Linha extends StatelessWidget {
  const _Linha(this.fracao, this.altura);
  final double fracao;
  final double altura;
  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    widthFactor: fracao,
    child: Container(
      height: altura,
      decoration: BoxDecoration(
        color: _silhueta,
        borderRadius: BorderRadius.circular(4),
      ),
    ),
  );
}

/// Oscila a opacidade do filho enquanto o conteúdo carrega.
class _Pulso extends StatefulWidget {
  const _Pulso({required this.child});
  final Widget child;
  @override
  State<_Pulso> createState() => _PulsoState();
}

class _PulsoState extends State<_Pulso> with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    lowerBound: 0.55,
    upperBound: 1,
  )..repeat(reverse: true);
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: controller, child: widget.child);
}
