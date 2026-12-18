# Guia do Pulso

[Voltar ao início](../README.md) · [Baixar a versão 1.0](https://github.com/pedrohguimaraes/pulso-mac/releases/tag/v1.0)

## Verificar o download

Baixe `Pulso-1.0-universal.dmg` e `SHA256SUMS.txt` da [mesma versão no GitHub](https://github.com/pedrohguimaraes/pulso-mac/releases/tag/v1.0). Deixe os dois arquivos na pasta Downloads com os nomes originais. Use o Terminal para conferir o arquivo.

```sh
cd "$HOME/Downloads"
shasum -a 256 -c SHA256SUMS.txt
```

O resultado esperado é `Pulso-1.0-universal.dmg: OK`. Compare também com o SHA-256 publicado abaixo para a versão 1.0.

```text
afdddd639e6cdef615f8f850f58b41f63ff1aa86919fe9245baf499bd7388320
```

Se a verificação falhar, descarte o arquivo e baixe-o de novo pela página da versão. O SHA-256 confirma que os bytes coincidem com a referência publicada. Ele não comprova a identidade do desenvolvedor.

## Primeira abertura

1. Abra o DMG, arraste **Pulso** para **Aplicativos**, ejete a imagem e abra o app instalado.
2. Caso o macOS informe que não consegue verificar o desenvolvedor, leia a [explicação da Apple](https://support.apple.com/pt-br/102445). O Pulso 1.0 usa assinatura local e não passou pela notarização.
3. Só se confiar na procedência do arquivo, após tentar abrir o app, procure **Ajustes do Sistema → Privacidade e Segurança → Abrir Mesmo Assim**. Autorize apenas o Pulso. Se o macOS identificar malware, dano ou alteração do aplicativo, interrompa a instalação.

Em um Mac gerenciado, a organização pode restringir a abertura de aplicativos. Consulte o administrador se a opção de autorização estiver indisponível.

## Controles

| Ação | Resultado |
| --- | --- |
| Clicar nos indicadores | Abre ou recolhe o painel. Clicar fora também o recolhe. |
| Clicar com o botão direito ou usar a engrenagem | Mostra opções da barra, início automático e saída. |
| Escolher **CPU e RAM** ou **Só o ícone** | Reduz o espaço ocupado na barra. |
| Passar o cursor em uma linha | Mostra a quantidade de processos e até dez identificadores (PIDs). |
| Clicar em **Monitor de Atividade** | Abre o utilitário do macOS para investigar os processos. |
| Marcar **Iniciar ao fazer login** | Solicita ao macOS que abra o Pulso na próxima sessão. O sistema pode pedir aprovação. |

## Como ler o painel

| Indicador | Interpretação |
| --- | --- |
| CPU na barra | Percentual médio de ocupação dos núcleos entre duas amostras. |
| GPU | Utilização informada pelo driver gráfico. O pico considera o histórico disponível, limitado a um minuto. |
| Memória | Estimativa da RAM usada por apps, memória fixa do sistema e compressor. Exclui páginas descartáveis e cache de arquivos recuperável. |
| Pressão da RAM | Sinal do kernel sobre a capacidade de atender à demanda. Observe esse indicador junto com a evolução do swap. |
| Comprimida | RAM física ocupada pelo compressor. Essa parcela já entra no cálculo de memória usada. |
| Swap | Espaço que o macOS usa no disco para a memória virtual. Um valor alto isolado não mostra se há transferências intensas neste momento. |
| Estado térmico | Classificação fornecida pelo macOS. O Pulso não mede a temperatura em graus nem a rotação das ventoinhas. |
| Ligado há | Tempo desde a última inicialização do Mac. |

A [documentação do Monitor de Atividade](https://support.apple.com/pt-br/guide/activity-monitor/actmntr34865/mac) explica como interpretar a pressão de memória do sistema.

### Por que um app pode passar de 100% de CPU?

No ranking, 100% equivale à capacidade de um núcleo. Um aplicativo a 150% ocupou o equivalente a um núcleo e meio durante a medição. A barra superior considera o conjunto dos núcleos. As linhas de cada ranking comparam o consumo do item com o do primeiro colocado.

### Por que os números de memória podem divergir?

Os rankings somam a coluna `MEM` do `top` por grupo de processos. A memória contabilizada por aplicativo pode incluir páginas comprimidas e recursos compartilhados. Somar os itens não reproduz a quantidade de RAM física em uso. O Monitor de Atividade também pode capturar as amostras em outro instante.

O Pulso agrupa auxiliares pelo pacote do app. ChatGPT e Codex aparecem juntos, assim como os processos Node.js. Uma máquina virtual entra no grupo Docker quando a associação é confirmada. Navegadores aparecem por aplicativo, sem detalhamento por guia.

## Solução de problemas

| Sintoma | O que conferir |
| --- | --- |
| A primeira lista mostra “Medindo CPU…” | Aguarde a segunda amostra, em geral cerca de três segundos. |
| A GPU mostra um traço | O driver pode não expor esse dado. A opção **CPU e RAM** oculta a coluna na barra. |
| O painel não aparece no Dock | Veja a barra de menus. Se faltar espaço, abra o Pulso novamente pelo Finder e selecione o modo compacto na engrenagem. |
| A lista parou de atualizar | Feche e reabra o painel para reiniciar o coletor. A coleta é suspensa com a tela em repouso. |
| O processo `top` aparece no ranking | É o utilitário do sistema que fornece os dados do painel. A instância iniciada pelo Pulso é encerrada ao recolher o painel. |

## Privacidade

O aplicativo processa as medições localmente. Para reconhecer aplicativos, consulta identificadores e caminhos dos processos. Quando encontra uma máquina virtual, verifica a qual app ela pertence. O histórico de uso fica em memória por até um minuto e é descartado ao sair. A preferência da barra é gravada localmente. O macOS administra o início ao fazer login.

Os nomes dos aplicativos podem aparecer em capturas de tela. Revise o conteúdo antes de compartilhá-las em uma issue pública.

## Atualizar e remover

**Atualização manual.** Escolha **Sair do Pulso**, baixe a nova versão em [Releases](https://github.com/pedrohguimaraes/pulso-mac/releases), confira o arquivo e substitua o aplicativo em **Aplicativos**. Abra o Pulso novamente.

**Desinstalação.** Desmarque **Iniciar ao fazer login** se a opção estiver ativa, escolha **Sair do Pulso** e mova o app para a Lixeira. Se instalou por `make install`, o app está em `~/Applications`.
