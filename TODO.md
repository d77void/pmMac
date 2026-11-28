# TODO

O que ainda falta fazer no pmMac. Tudo o que está no `main` passou nas verificações automáticas (configuração do Niri, sintaxe dos QML, traduções e `qmldir`), mas **ainda não foi testado no ecrã**.

## 1. Ramo por integrar

- [ ] **`tray-fix`**: clique nos ícones da bandeja abre a app de forma fiável.
  ```sh
  git fetch && git checkout tray-fix && pmmac run
  ```
  Clica nos ícones de Telegram, Discord, Steam, Nextcloud e afins, com a janela aberta e fechada. Se alguma falhar, vê o `id` e o `title` dela em `qs log -c pmmac`.
  Se estiver bom:
  ```sh
  git checkout main && git merge --no-ff tray-fix && git push
  ```

## 2. Testar no ecrã

Reinicia o pmMac depois de `git pull` (ou `make install`). Ver erros com `qs log -c pmmac`.

- [ ] **Dock**: altura de 64 px, Launchpad no início, Transferências no fim (Stacks) com a grelha de ficheiros recentes.
- [ ] **Barra**: rede, volume com %, ícones da bandeja, ☾ do Não incomodar, ponto de notificações por ler, orbe do assistente.
- [ ] **Launchpad** (Mod+Ctrl+G): páginas, pesquisa, setas, Esc, clique direito para fixar na Dock.
- [ ] **Notificações**:
  ```sh
  notify-send "Olá" "Teste"
  notify-send -A ok=Abrir "Com ação" "Clica no botão"
  notify-send -u critical "Urgente" "Fica até fechar"
  ```
  Verifica os avisos, a Central (clique no relógio ou Mod+Ctrl+N), o calendário e o Não incomodar. Desliga antes o mako, dunst ou swaync.
- [ ] **Relógio**: clique abre a Central; clique direito alterna 12/24 h.
- [ ] **Centro de Controlo**: A tocar agora com música a tocar, teclas multimédia, painel de Bluetooth.
- [ ] **Pesquisa** (Mod+Ctrl+Space): contas (`2*17+3`, `15% * 80`), ficheiros, ações. Enter numa conta copia o resultado.
- [ ] **Emojis** (Mod+Ctrl+E): pesquisa em português, categorias e recentes. Instala o `wtype` para escrever o emoji diretamente na app.
- [ ] **Capturas**: Mod+Shift+3, Mod+Shift+4, Mod+Shift+5 (barra e temporizador), miniatura no canto.
- [ ] **Files**: Espaço para a pré-visualização rápida (imagem, texto, PDF, vídeo, pasta). Precisa do `pdftoppm` e do QtMultimedia.
- [ ] **Assistente** (orbe ou Mod+Ctrl+A) com o Ollama a correr.
- [ ] **`colours-pmMac.kdl`**: cantos, sombras, borda e o alternador Mod+Tab com o estilo do pmMac.
- [ ] **Cantos ativos**: vêm desligados. Para testar, põe `topLeft: "overview"` no `Settings.qml`.

## 3. Limpar ramos no GitHub

Estes já estão no `main` e podem ser apagados (a sessão do Claude não tem permissão para apagar ramos):

```sh
git push origin --delete launchpad notifications control-center quicklook spotlight \
    hot-corners screenshot tray calendar stacks emoji app-switcher
```

Depois de integrar o `tray-fix`, apaga também esse.

## 4. Próximas funcionalidades

- [ ] **Contador de notificações nos ícones da Dock**, como os números vermelhos do macOS. As notificações já guardam a app (`desktopEntry`, `appName`).
- [ ] **Eventos no calendário** a partir do `khal` ou de ficheiros `.ics`.
- [ ] **Night Shift** no Centro de Controlo, com o `wlsunset` ou o `gammastep`.
- [ ] **Modo claro** (Aspeto claro/escuro). O `Theme.qml` só tem cores escuras.

## 5. Limitações conhecidas

- **Bluetooth**: dispositivos que pedem PIN precisam de um agente de emparelhamento (`bluetoothctl` ou Blueman).
- **Bandeja**: os menus das apps usam o estilo do Qt, não o do pmMac.
- **Launchpad**: fica por cima da Dock e da barra (decidido; o Esc fecha sempre).
- **Notificações**: só um servidor pode correr; com o mako, dunst ou swaync ativos, o pmMac não recebe notificações.
- **Emojis**: só até ao Emoji 16.0 e sem variantes de tom de pele. Para atualizar, gera de novo o `EmojiData.js` a partir do `emoji-test.txt` do Unicode e das anotações do CLDR.
