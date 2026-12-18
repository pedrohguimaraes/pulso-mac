# Desenvolvimento no macOS

[Início](../README.md) · [Guia de uso](guia.md) · [Versões publicadas](https://github.com/pedrohguimaraes/pulso-mac/releases)

## Preparar o ambiente

Use um Mac com macOS 13 ou posterior e uma sessão gráfica para os testes da interface. A versão 1.0 foi compilada com as ferramentas de linha de comando da Apple, Swift 6.1.2 em modo Swift 5 e SDK macOS 15.5. Não há pacotes de terceiros a instalar.

Se ainda não tiver as ferramentas, instale-as com `xcode-select --install`. Depois de concluir a instalação, confira o compilador e o SDK.

```sh
xcrun swiftc --version
xcrun --show-sdk-version
```

## Compilar e executar

```sh
git clone https://github.com/pedrohguimaraes/pulso-mac.git
cd pulso-mac
git switch --detach v1.0
make
open .build/Pulso.app
```

O alvo padrão compila a arquitetura da máquina e assina o pacote localmente. Para abrir o painel já na inicialização, saia de qualquer instância em execução e rode `open .build/Pulso.app --args --show`.

Para instalar no diretório de aplicativos da conta atual, use `make install` e abra `~/Applications/Pulso.app`. Evite manter duas cópias ativas. O identificador do pacote é `br.com.pedroguimaraes.Pulso`.

## Verificações

| Comando | O que verifica |
| --- | --- |
| `make test` | Contadores de CPU, classificação da pressão, conversão de unidades, agrupamento, leitura de dados fragmentados e duas amostras locais do `top`. |
| `make integration` | Abre e fecha um painel temporário duas vezes, confere os rankings e verifica se o subprocesso termina, inclusive no fechamento antecipado. |
| `make preview` | Renderiza a barra e o painel claro e escuro em `.build/` usando dados reais da máquina local. |
| `make package` | Compila as duas arquiteturas, monta o app universal, verifica a assinatura e valida a imagem de disco. |

Os testes que usam o sistema em tempo real podem exibir nomes de aplicativos no Terminal e nas imagens. O diretório `.build/` fica fora do Git. Não compartilhe essas saídas sem revisá-las.

## Gerar o DMG universal

```sh
make package
cd .build
hdiutil verify Pulso-1.0-universal.dmg
shasum -a 256 Pulso-1.0-universal.dmg
```

O script [package.sh](../Tools/package.sh) lê a versão do [Info.plist](../Info.plist), compila para `arm64` e `x86_64` e combina os binários com `lipo`. A imagem contém apenas o aplicativo, um atalho para `/Applications` e o [guia de instalação](../Tools/Leia-me.txt).

O SHA-256 publicado vale para o arquivo distribuído pelo GitHub. Metadados do sistema de arquivos, a assinatura local e as ferramentas da máquina podem alterar o hash de uma nova compilação. Um DMG criado localmente não é notarizado automaticamente.

## Arquitetura e fontes de dados

| Arquivo | Responsabilidade |
| --- | --- |
| [Pulso.swift](../Sources/Pulso.swift) | Mantém o item de barra, abre o painel, coordena os temporizadores, interrompe a coleta no repouso das telas e gerencia o início ao fazer login. |
| [Metrics.swift](../Sources/Metrics.swift) | Lê CPU e memória pelas APIs Mach, swap e pressão via `sysctl`, GPU pelo IOKit e estado térmico por `ProcessInfo`. |
| [Processes.swift](../Sources/Processes.swift) | Executa o `top`, interpreta as amostras, resolve nomes com `proc_pidpath` e agrupa os processos. |
| [Dashboard.swift](../Sources/Dashboard.swift) | Mantém o histórico recente e exibe os gráficos, diagnósticos e rankings em SwiftUI. |
| [Status.swift](../Sources/Status.swift) | Desenha o indicador compacto da barra de menus. |
| [Icon.swift](../Tools/Icon.swift) | Desenha o ícone do aplicativo com AppKit. |

O coletor inicia `/usr/bin/top -l 0 -s 3 -R -F -o pid -stats pid,cpu,mem,command` com `LC_ALL=C`. A primeira leitura fornece memória. As seguintes calculam CPU no intervalo entre amostras. O registro do PID 0 e o início do próximo bloco delimitam as amostras. Para atribuir uma máquina virtual ao Docker, o app consulta o identificador do pacote com `launchctl print pid/<PID>`.

A leitura da GPU depende da propriedade `Device Utilization %` do serviço `AGXAccelerator`. Se ela não existir no driver, o painel indica indisponibilidade. A versão 1.0 não oferece medição de GPU por aplicativo nem um sensor de temperatura em graus.

## Preparar uma nova versão

1. Atualize `CFBundleShortVersionString` e `CFBundleVersion` no `Info.plist`, o texto do instalador e o histórico de alterações.
2. Execute os testes em uma sessão gráfica e gere a imagem com `make package`.
3. Monte o DMG, copie o app para outro diretório e verifique a assinatura, o funcionamento e o encerramento do coletor.
4. Gere `SHA256SUMS.txt` no diretório do DMG com `shasum -a 256 NomeDoArquivo.dmg > SHA256SUMS.txt`.
5. Atualize os links e a soma de verificação na documentação. Publique a versão com a tag correspondente ao código, anexe o DMG e o arquivo de hashes, baixe os anexos novamente e confira com `shasum -a 256 -c SHA256SUMS.txt`.
