<p align="center">
  <img src="docs/imagens/pulso.png" width="88" height="88" alt="">
</p>
<h1 align="center">Pulso para macOS</h1>
<p align="center">CPU, GPU e memória na barra de menus. Um clique mostra quais apps estão usando mais recursos.</p>
<p align="center">
  <strong><a href="https://github.com/pedrohguimaraes/pulso-mac/releases/download/v1.0/Pulso-1.0-universal.dmg">Baixar o Pulso 1.0 para Mac</a></strong>
  · <a href="https://github.com/pedrohguimaraes/pulso-mac/releases/tag/v1.0">Notas e SHA-256</a>
  · <a href="docs/guia.md">Guia de uso</a>
  · <a href="docs/desenvolvimento.md">Compilar o código</a>
</p>

<p align="center">macOS 13 ou posterior · Apple Silicon e Intel · 1,38 MB · Interface em português</p>

## Instalação

1. Baixe o [arquivo DMG](https://github.com/pedrohguimaraes/pulso-mac/releases/download/v1.0/Pulso-1.0-universal.dmg) e abra-o no Finder.
2. Arraste **Pulso** para **Aplicativos** e ejete o disco.
3. Abra **Aplicativos → Pulso**. Procure os percentuais no alto da tela, perto do relógio. O app fica na barra de menus e não aparece no Dock.

> [!IMPORTANT]
> A versão 1.0 tem assinatura local *ad hoc*, sem certificado Developer ID e sem notarização da Apple. O macOS pode bloquear a primeira abertura. Antes de autorizar, [confira a origem e o SHA-256 do arquivo](docs/guia.md#verificar-o-download) e leia a [orientação da Apple](https://support.apple.com/pt-br/102445).

## O que aparece na barra

<p align="center">
  <img src="docs/imagens/bar.png" width="153" alt="Exemplo da barra com CPU em 24%, GPU em 18% e RAM em 62%">
</p>

Clique para ver o histórico de até um minuto, o estado térmico, a pressão de memória, o swap e os seis maiores consumidores de CPU e memória. Passe o cursor sobre uma linha para identificar os processos do grupo. O atalho inferior abre o Monitor de Atividade.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/imagens/dark.png">
    <img src="docs/imagens/light.png" width="464" alt="Painel do Pulso com gráficos, diagnóstico e dois rankings lado a lado">
  </picture>
  <br><sub>Prévia com dados de exemplo · <a href="docs/imagens/light.png">Modo claro</a> · <a href="docs/imagens/dark.png">Modo escuro</a></sub>
</p>

Na **engrenagem** ou com o **clique direito** nos indicadores, escolha a exibição completa, apenas CPU e RAM ou só o ícone. O início ao fazer login é opcional.

## Compatibilidade e privacidade

- O DMG inclui executáveis para Apple Silicon e Intel. A execução foi testada em um M3 Pro. A leitura da GPU depende do driver e pode ficar indisponível, especialmente em Macs Intel.
- O Pulso lê as métricas no próprio Mac. Os gráficos ficam em memória. O app não envia telemetria nem exige conta.
- A barra atualiza aproximadamente a cada três segundos. A lista de processos é coletada somente com o painel aberto. A coleta pausa quando as telas entram em repouso.

## Saiba mais

- [Como interpretar as métricas, resolver problemas, atualizar e desinstalar](docs/guia.md)
- [Como compilar, testar e gerar um DMG universal](docs/desenvolvimento.md)
- [Histórico de versões](CHANGELOG.md)
- [Relatar um problema](https://github.com/pedrohguimaraes/pulso-mac/issues/new) — inclua o modelo do Mac, a versão do macOS e os passos para reproduzir o problema. Oculte informações pessoais nas capturas.
