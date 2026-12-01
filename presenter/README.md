# Mapa da loja

Execute os comandos a partir de `presenter/`, no notebook com Flutter e Go 1.22 ou superior instalados. O build compila o servidor na pasta vizinha `mockup-server/` e o inclui no aplicativo.

| Para | Comando |
| --- | --- |
| Instalar as dependências Dart | `flutter pub get` |
| Apresentar no Linux | `flutter run -d linux` |
| Gerar o APK para instalar no Android | `flutter build apk --release` |

A opção `-d linux` seleciona o desktop Linux como dispositivo. A opção `--release` gera a versão otimizada. O APK fica em `build/app/outputs/flutter-apk/app-release.apk`. Para esta demonstração, o projeto usa a chave de depuração local para assinar o APK. A compilação Android usa o SDK e o NDK configurados pelo Flutter e o compilador Go do notebook.

O aplicativo inicia a sala no centro. Selecione uma seta para ver o produto. A direção atual fica bloqueada até você escolher outra. Abra o Histórico para ver as visitas da sessão em ordem inversa. O mapa aceita zoom e as fotos acompanham o aplicativo.
