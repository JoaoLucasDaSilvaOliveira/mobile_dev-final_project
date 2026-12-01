# Descoberta de produtos por direção

O trabalho de Desenvolvimento Mobile simula uma visita a uma loja. O visitante escolhe uma direção na planta da sala e recebe a foto, o nome e a descrição do produto associado. A proposta original em `Descrição do projeto final.txt` prevê cadastro, login e descoberta de uma URL via BLE. Nesta demonstração, as setas simulam a descoberta e o visitante já entra na sala.

## Presenter em Flutter

O Scaffold tem duas abas na barra inferior. O GoRouter controla as rotas e o Riverpod compartilha o produto atual e o histórico entre elas.

| Aba | O que aparece | O que acontece |
| --- | --- | --- |
| Navegação | Planta da sala, marcador azul com orientação, quatro setas e espaço para um produto | Um toque consulta a direção escolhida. A resposta preenche o cartão com imagem, nome e descrição. |
| Histórico | Direção e dados do produto de cada consulta bem-sucedida | As visitas mais recentes aparecem primeiro. A lista começa vazia. |

O mapa usa [PhotoView.customChild](https://pub.dev/packages/photo_view), um widget externo de zoom e deslocamento. Ele exibe a planta e o marcador na mesma superfície, mantendo a posição ao ampliar o mapa. As imagens dos quatro produtos acompanham o app para permitir a demonstração offline.

### Cartão do produto

A aba Navegação reserva espaço para o produto desde a abertura. A imagem ocupa a maior parte do cartão, com o nome e a descrição logo abaixo.

| Estado | Conteúdo |
| --- | --- |
| Antes do primeiro movimento | Ícone de imagem com o rótulo “Imagem do produto”, espaço do nome e instrução para escolher uma direção. |
| Consulta em andamento | Skeleton no espaço da foto e nas duas linhas de texto. A animação respeita a preferência de movimento reduzido do dispositivo. |
| Produto recebido | Foto, nome e descrição ocupam os mesmos espaços. |
| Falha | O cartão volta a mostrar o último produto recebido ou a indicação inicial. O erro aparece abaixo dele. |

## Mockup server em Go

Em `mockup-server/`, usar `net/http` e `encoding/json` da biblioteca padrão. O catálogo é um array `[4]Produto`. Cada produto tem `imagem` (endereço), `nome` e `descricao`.

A única operação do servidor é `GET /produtos/{indice}`:

| Condição | Resposta |
| --- | --- |
| Token correto e índice inteiro de 0 a 3 | 200 e um objeto JSON com os três campos do produto |
| Token ausente ou incorreto | 401 |
| Token correto e índice fornecido inválido ou fora do intervalo | 400 |

## Inicialização local

1. O presenter gera uma chave aleatória por execução e inicia o processo `mockup-server`, passando a chave como argumento.
2. O servidor escuta em `127.0.0.1`. O sistema escolhe uma porta livre e o servidor comunica a porta ao presenter pela saída padrão assim que está pronto.
3. O presenter habilita as setas e envia `Authorization: Bearer <chave>` em cada consulta. O servidor valida a chave antes de consultar o array.
4. Ao encerrar a sessão, o presenter encerra o processo que iniciou. A chave só vale para essa execução.

## Movimento e histórico

| Seta | Índice |
| --- | --- |
| Frente ↑ | 0 |
| Direita → | 1 |
| Trás ↓ | 2 |
| Esquerda ← | 3 |

O visitante começa no centro, com as quatro setas disponíveis. Cada direção corresponde a um destino fixo. Depois de uma resposta válida, o marcador vai ao destino, o cartão mostra o produto e o histórico recebe uma visita. A seta do destino atual escurece e fica desabilitada. Tocá-la novamente não gera requisição nem visita. Ao chegar a outro destino, a seta anterior volta a funcionar.

Durante uma consulta, as setas ficam temporariamente desabilitadas. Uma falha preserva a última posição e o histórico, mostra uma mensagem e libera nova tentativa. Trocar de aba preserva o estado da sessão. Reabrir o aplicativo inicia outra sessão no centro.

## Distribuição

No notebook com Linux, o presenter inicia o executável distribuído ao lado dele. No Android, o APK leva o executável Go compilado para a arquitetura do aparelho. O presenter o inicia a partir do diretório nativo instalado pelo Android. Nos dois casos a comunicação ocorre no próprio dispositivo.

[Esboço das abas Navegação e Histórico no Figma](https://www.figma.com/design/ENHbekTtquQ3L8QHtxU1nL)
