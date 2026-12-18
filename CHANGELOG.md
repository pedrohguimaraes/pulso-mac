# Histórico de versões

## [1.0](https://github.com/pedrohguimaraes/pulso-mac/releases/tag/v1.0) · 18 de dezembro de 2026

Primeira versão do Pulso para macOS 13 ou posterior.

- Indicador de CPU, GPU e memória na barra de menus em três modos de exibição.
- Painel com gráficos do último minuto, tempo desde a inicialização, estado térmico, pressão de memória, memória comprimida e swap.
- Duas listas com até seis aplicativos ou serviços por consumo de CPU e memória. Os identificadores dos processos aparecem ao passar o cursor sobre a linha.
- Atalho para o Monitor de Atividade, início ao fazer login opcional e pausa da coleta no repouso das telas.
- DMG universal para Apple Silicon e Intel com verificação SHA-256.

A execução foi testada em Apple Silicon. A leitura da GPU varia por driver. O aplicativo usa assinatura local e não foi notarizado pela Apple.

[Guia de instalação e uso](docs/guia.md) · [Compilação e testes](docs/desenvolvimento.md)
