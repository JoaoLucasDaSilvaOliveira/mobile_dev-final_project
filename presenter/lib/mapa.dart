import 'package:flutter/material.dart';
import 'package:photo_view/photo_view.dart';

import 'visitas.dart';

class Mapa extends StatelessWidget {
  const Mapa({super.key, required this.destino});
  final Posicao? destino;

  static const expositores = [
    Rect.fromLTWH(107, 28, 136, 24),
    Rect.fromLTWH(286, 79, 31, 112),
    Rect.fromLTWH(107, 218, 136, 24),
    Rect.fromLTWH(33, 79, 31, 112),
  ];

  static Offset ponto(Posicao posicao) {
    final rect = expositores[posicao.expositor.index];
    final fracao = (posicao.reparticao + 0.5) / reparticoesPorExpositor;
    return switch (posicao.expositor) {
      Direcao.frente => Offset(
        rect.left + rect.width * fracao,
        rect.bottom + 19,
      ),
      Direcao.tras => Offset(rect.left + rect.width * fracao, rect.top - 19),
      Direcao.direita => Offset(
        rect.left - 32,
        rect.top + rect.height * fracao,
      ),
      Direcao.esquerda => Offset(
        rect.right + 32,
        rect.top + rect.height * fracao,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final posicao = destino;
    final centro = posicao == null ? const Offset(175, 135) : ponto(posicao);
    final layer = SizedBox(
      width: 350,
      height: 270,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _Planta(destino))),
          AnimatedPositioned(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            left: centro.dx - 15,
            top: centro.dy - 15,
            child: CircleAvatar(
              radius: 15,
              backgroundColor: const Color(0xffc4dcff),
              child: CircleAvatar(
                radius: 11,
                backgroundColor: const Color(0xff2168bb),
                child: RotatedBox(
                  quarterTurns: posicao?.expositor.index ?? 0,
                  child: const Icon(
                    Icons.navigation_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Semantics(
      label: posicao == null
          ? 'Mapa, no centro da sala'
          : 'Mapa, expositor ${posicao.expositor.rotulo}, repartição ${posicao.reparticao + 1}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(
          aspectRatio: 350 / 190,
          child: PhotoView.customChild(
            childSize: const Size(350, 270),
            backgroundDecoration: const BoxDecoration(color: Color(0xffe0ede7)),
            minScale: PhotoViewComputedScale.contained,
            initialScale: PhotoViewComputedScale.contained,
            maxScale: PhotoViewComputedScale.contained * 2,
            child: layer,
          ),
        ),
      ),
    );
  }
}

class _Planta extends CustomPainter {
  _Planta(this.destino);
  final Posicao? destino;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0xffd5e5dc);
    for (double x = 0; x < size.width; x += 16) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += 16) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
    final sala = RRect.fromLTRBR(21, 19, 329, 251, const Radius.circular(5));
    canvas.drawRRect(sala, p..color = const Color(0xfff4f7ed));
    canvas.drawRRect(
      sala,
      p
        ..color = const Color(0xff647c72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    p.style = PaintingStyle.fill;
    for (final direcao in Direcao.values) {
      final rect = Mapa.expositores[direcao.index];
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3)),
        p
          ..color = direcao == destino?.expositor
              ? const Color(0xffbdd6cb)
              : const Color(0xffdae5db),
      );
      p
        ..color = const Color(0xffb1c6b9)
        ..strokeWidth = 1;
      for (var i = 1; i < reparticoesPorExpositor; i++) {
        if (rect.width > rect.height) {
          final x = rect.left + rect.width * i / reparticoesPorExpositor;
          canvas.drawLine(
            Offset(x, rect.top + 3),
            Offset(x, rect.bottom - 3),
            p,
          );
        } else {
          final y = rect.top + rect.height * i / reparticoesPorExpositor;
          canvas.drawLine(
            Offset(rect.left + 3, y),
            Offset(rect.right - 3, y),
            p,
          );
        }
      }
      for (var i = 0; i < reparticoesPorExpositor; i++) {
        canvas.drawCircle(
          Mapa.ponto((expositor: direcao, reparticao: i)),
          4,
          p..color = const Color(0xff87a497),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Planta oldDelegate) => oldDelegate.destino != destino;
}
