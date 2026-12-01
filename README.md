# Trabalho Final - Desenvolvimento Mobile
![Flutter](https://img.shields.io/badge/Flutter-%2302569B.svg?style=for-the-badge&logo=Flutter&logoColor=white)![Go](https://img.shields.io/badge/go-%2300ADD8.svg?style=for-the-badge&logo=go&logoColor=white)

Criando a versão mais básica possível do meu projeto de TCC, basicamente apenas o core da ideia.


## Motivo da existência do trabalho
Cada vez mais o mercado de consumo está voltado ao digital, em especial o varejo. E ao passo que esse novo mercado evolui, o mercado tradicional se estagna cada vez mais. 
Meu aplicativo pretende oferecer uma invocação tecnológica capaz de integrar o consumo plugado com o desplugado por meio de comunicação bluetooth BLE de alta performance.


## Brainstorm
Leia [Ideia](docs/IDEA.md) para entender a proposta e funcionalidades abrangidas.


## Ferramentas utilizada
- Flutter: biblioteca de componentes de interface Dart.
- Go: linguagem de programação utilizada para simular um servidor. Devido à arquitetura criada, permite funcionamento offline e "seguro".


## Informação importante:
O servidor mockup criado aceita apenas requisições que enviam um segredo conhecido. É criada uma espécie de handshake entre o *presenter* e o *servidor-mockup local*. O sistema atual não considera HTTPS ou criptografia de sockets ou criptografia de ponta-a-ponta. É sugerido para futuros usos maiores, a implementação de tais medidas de segurança.
