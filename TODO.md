# TODO

O que ainda falta fazer no pmMac. Tudo o que está no `main` passou nas verificações automáticas (configuração do Niri, sintaxe dos QML, traduções e `qmldir`), mas **ainda não foi testado no ecrã**.

## 0. Por testar no ecrã (ramo `greeter-e-afinacoes`)

- [ ] **Greeter** (`pmmac greeter` no greetd): lista de sessões, último utilizador e sessão, Tab e Ctrl + ←/→, Reiniciar e Desligar, wallpaper próprio e `/etc/pmmac/greeter-wallpaper`. Trocar a imagem provisória `assets/greeter-wallpaper.jpg` por um dos nossos wallpapers.
- [ ] **Avatar** com `pmmac avatar IMAGEM`: aparece no bloqueio (`~/.face`) e no greeter (`/var/lib/AccountsService/icons/`); sem imagem, a inicial.
- [ ] **Menu de sessão** com setas, Tab e Enter (Reiniciar e Desligar pedem um segundo Enter).
- [ ] **Clique fora** de um popup fecha-o, também por cima da barra e da Dock.
- [ ] **Pesquisa** abre só com a linha de pesquisa e cresce e encolhe com os resultados.

## 1. Clique esquerdo na bandeja

- [ ] Clique esquerdo nos ícones da bandeja abre a app de forma fiável. **Ainda não funciona** com o Steam.
  - O clique direito (menu da app) já funciona: faltava o `//@ pragma UseQApplication` no `shell.qml`.
  - O Steam usa o protocolo Ayatana e não tem ação "abrir", só o menu. Uma tentativa (focar a janela pelo Niri, ou abrir o menu ao fim de 0,7 s quando não aparece janela) não abriu nada no ecrã e ficou por perceber porquê. O ramo `tray-fix` foi apagado; o commit continua recuperável com `git show dd2c0ed` enquanto o Git não o limpar.
  - Alternativa simples: o clique esquerdo abre sempre o menu quando a app não tem janela.
  - **Voltar a testar**: a dica da bandeja ficava por cima do ícone e engolia o clique (corrigido a 29/11). Pode ter sido essa a causa do "não abre nada".

## 2. Testado no ecrã (2026-11-28 e 29)

Tudo o que estava na lista foi testado no ecrã e funciona: Dock e Stacks, barra, Launchpad, notificações (avisos, ações, Central, calendário, Não incomodar), relógio, Centro de Controlo, Bluetooth, Pesquisa, Emojis, Capturas (ecrã, janela, seleção, barra, temporizador, miniatura), pré-visualização rápida no Files (imagem, texto, PDF, vídeo, pasta), Assistente, `colours-pmMac.kdl` e Cantos ativos.

## 3. Corrigido no ecrã (2026-11-28 e 29)

- Menus da bandeja (clique direito) não abriam: faltava `//@ pragma UseQApplication` no `shell.qml`. **Reinicia o pmMac** para ter efeito.
- Interruptor do Bluetooth saía pela borda do painel.
- Stacks diziam "Esta pasta está vazia" com ficheiros na pasta (o `FolderListModel` ordenado por data não avisa quando a contagem muda).
- Stacks transbordavam por cima da Dock em vez de crescer para cima.
- Apps com `DBusActivatable=true` (Geary, Telegram) não abriam a partir do pmMac: o `niri-pmmac.kdl` passa o ambiente do ecrã ao D-Bus no arranque (`dbus-update-activation-environment`).
- Bluetooth: o emparelhamento falhava (adaptador não emparelhável e sem agente; o pmMac corre agora o `bluetoothctl` como agente com o painel aberto), esquecer falhava com o adaptador preso em "ligado" mas desligado, e os interruptores do Bluetooth e do Wi-Fi deixavam de seguir o estado real depois de um clique.
- Launchpad demorava ~2 s a abrir: ícones passaram a carregar em segundo plano e a grelha só é montada quando o tamanho é conhecido.
- Launchpad: o PageDown voltava atrás com o ponteiro em cima da grelha, e a roda do rato não mudava de página.
- Dicas (tooltips) na Dock, na barra de cima e na barra das Capturas ficavam por cima do ponteiro e engoliam o clique seguinte. Passaram a ser janelas próprias (`WindowToolTip.qml`).
- Calendário: noutros meses, o título mostrava o dia e o dia da semana de hoje.
- Files: "1 itens" passou a "1 item".

## 4. Próximas funcionalidades

- [ ] **Contador de notificações nos ícones da Dock**, como os números vermelhos do macOS. As notificações já guardam a app (`desktopEntry`, `appName`).
- [ ] **Eventos no calendário** a partir do `khal` ou de ficheiros `.ics`.
- [ ] **Night Shift** no Centro de Controlo, com o `wlsunset` ou o `gammastep`.
- [ ] **Modo claro** (Aspeto claro/escuro). O `Theme.qml` só tem cores escuras.

## 5. Limitações conhecidas

- **Bluetooth**: o agente do pmMac só aceita dispositivos sem PIN (ratos, comandos, auscultadores). Os que pedem PIN ou confirmação de código, como telemóveis, precisam de outro agente, como o Blueman.
- **Bandeja**: os menus das apps usam o estilo do Qt, não o do pmMac.
- **Launchpad**: fica por cima da Dock e da barra (decidido; o Esc fecha sempre).
- **Apps D-Bus**: sem a linha `dbus-update-activation-environment` do `niri-pmmac.kdl` (por exemplo, se não o incluíres), apps como o Geary e o Telegram não abrem a partir do pmMac em sessões sem systemd.
- **Notificações**: só um servidor pode correr; com o mako, dunst ou swaync ativos, o pmMac não recebe notificações.
- **Emojis**: só até ao Emoji 16.0 e sem variantes de tom de pele. Para atualizar, gera de novo o `EmojiData.js` a partir do `emoji-test.txt` do Unicode e das anotações do CLDR.
