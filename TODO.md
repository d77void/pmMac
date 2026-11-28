# TODO

O que ainda falta fazer no pmMac. Tudo o que está no `main` passou nas verificações automáticas (configuração do Niri, sintaxe dos QML, traduções e `qmldir`), mas **ainda não foi testado no ecrã**.

## 1. Ramo por integrar

- [ ] **`tray-fix`**: clique esquerdo nos ícones da bandeja abre a app de forma fiável. **Ainda não funciona**, não integrar.
  - O clique direito (menu da app) já funciona no `main`: faltava o `//@ pragma UseQApplication` no `shell.qml`.
  - O Steam usa o protocolo Ayatana e não tem ação "abrir", só o menu. O ramo devia abrir o menu ao fim de 0,7 s nesses casos, mas no ecrã não acontece. Falta perceber porquê (próximo passo: registar no `qs log` o que o recurso de 0,7 s vê).
  - Alternativa simples: o clique esquerdo abre sempre o menu quando a app não tem janela.
  - O ramo precisa de `git rebase main` antes de integrar.

## 2. Testar no ecrã

Reinicia o pmMac depois de `git pull` (ou `make install`). Ver erros com `qs log -c pmmac`.

- [ ] **Dock**: altura de 64 px e Launchpad no início.
- [x] **Stacks** (Transferências no fim da Dock): mostram os ficheiros da pasta e abrem por cima da Dock.
- [ ] **Barra**: rede, volume com %, ícones da bandeja, ☾ do Não incomodar, ponto de notificações por ler, orbe do assistente.
- [ ] **Launchpad** (Mod+Ctrl+G): páginas, pesquisa, setas, Esc, clique direito para fixar na Dock. Já abre em ~0,25 s (antes ~2 s) e abre apps D-Bus como o Geary e o Telegram, também depois de um login novo.
- [ ] **Notificações**:
  ```sh
  notify-send "Olá" "Teste"
  notify-send -A ok=Abrir "Com ação" "Clica no botão"
  notify-send -u critical "Urgente" "Fica até fechar"
  ```
  Verifica os avisos, a Central (clique no relógio ou Mod+Ctrl+N), o calendário e o Não incomodar. Desliga antes o mako, dunst ou swaync.
- [ ] **Relógio**: clique abre a Central; clique direito alterna 12/24 h.
- [x] **Centro de Controlo**: A tocar agora com música a tocar e teclas multimédia.
- [x] **Bluetooth**: emparelhar, ligar, desligar e esquecer dispositivos (rato, comando) a partir do painel.
- [ ] **Pesquisa** (Mod+Ctrl+Space): contas (`2*17+3`, `15% * 80`), ficheiros, ações. Enter numa conta copia o resultado.
- [ ] **Emojis** (Mod+Ctrl+E): pesquisa em português, categorias e recentes. Instala o `wtype` para escrever o emoji diretamente na app.
- [ ] **Capturas**: Mod+Shift+3, Mod+Shift+4, Mod+Shift+5 (barra e temporizador), miniatura no canto.
- [ ] **Files**: Espaço para a pré-visualização rápida (imagem, texto, PDF, vídeo, pasta). Precisa do `pdftoppm` e do QtMultimedia.
- [ ] **Assistente** (orbe ou Mod+Ctrl+A) com o Ollama a correr.
- [x] **`colours-pmMac.kdl`**: cantos, sombras, borda e o alternador Mod+Tab com o estilo do pmMac.
- [ ] **Cantos ativos**: vêm desligados. Para testar, põe `topLeft: "overview"` no `Settings.qml`.

## 3. Corrigido no ecrã (2026-11-28)

- Menus da bandeja (clique direito) não abriam: faltava `//@ pragma UseQApplication` no `shell.qml`. **Reinicia o pmMac** para ter efeito.
- Interruptor do Bluetooth saía pela borda do painel.
- Stacks diziam "Esta pasta está vazia" com ficheiros na pasta (o `FolderListModel` ordenado por data não avisa quando a contagem muda).
- Stacks transbordavam por cima da Dock em vez de crescer para cima.
- Apps com `DBusActivatable=true` (Geary, Telegram) não abriam a partir do pmMac: o `niri-pmmac.kdl` passa o ambiente do ecrã ao D-Bus no arranque (`dbus-update-activation-environment`).
- Bluetooth: o emparelhamento falhava (adaptador não emparelhável e sem agente; o pmMac corre agora o `bluetoothctl` como agente com o painel aberto), esquecer falhava com o adaptador preso em "ligado" mas desligado, e os interruptores do Bluetooth e do Wi-Fi deixavam de seguir o estado real depois de um clique.
- Launchpad demorava ~2 s a abrir: ícones passaram a carregar em segundo plano e a grelha só é montada quando o tamanho é conhecido.

## 4. Limpar ramos no GitHub

Estes já estão no `main` e podem ser apagados (a sessão do Claude não tem permissão para apagar ramos):

```sh
git push origin --delete launchpad notifications control-center quicklook spotlight \
    hot-corners screenshot tray calendar stacks emoji app-switcher
```

Depois de integrar o `tray-fix`, apaga também esse.

## 5. Próximas funcionalidades

- [ ] **Contador de notificações nos ícones da Dock**, como os números vermelhos do macOS. As notificações já guardam a app (`desktopEntry`, `appName`).
- [ ] **Eventos no calendário** a partir do `khal` ou de ficheiros `.ics`.
- [ ] **Night Shift** no Centro de Controlo, com o `wlsunset` ou o `gammastep`.
- [ ] **Modo claro** (Aspeto claro/escuro). O `Theme.qml` só tem cores escuras.

## 6. Limitações conhecidas

- **Bluetooth**: o agente do pmMac só aceita dispositivos sem PIN (ratos, comandos, auscultadores). Os que pedem PIN ou confirmação de código, como telemóveis, precisam de outro agente, como o Blueman.
- **Bandeja**: os menus das apps usam o estilo do Qt, não o do pmMac.
- **Launchpad**: fica por cima da Dock e da barra (decidido; o Esc fecha sempre).
- **Apps D-Bus**: sem a linha `dbus-update-activation-environment` do `niri-pmmac.kdl` (por exemplo, se não o incluíres), apps como o Geary e o Telegram não abrem a partir do pmMac em sessões sem systemd.
- **Notificações**: só um servidor pode correr; com o mako, dunst ou swaync ativos, o pmMac não recebe notificações.
- **Emojis**: só até ao Emoji 16.0 e sem variantes de tom de pele. Para atualizar, gera de novo o `EmojiData.js` a partir do `emoji-test.txt` do Unicode e das anotações do CLDR.
