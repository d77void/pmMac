pragma Singleton
import QtQuick
import Quickshell

QtObject {

    readonly property string messageLanguage: {
        const preferred = String(Quickshell.env("LANGUAGE") || "").split(":")
        const candidates = Quickshell.env("PMMAC_LOCALE") ? [] : preferred
        for (const locale of candidates.concat(localeName("LC_MESSAGES"))) {
            const language = locale.split(/[_\-.@]/)[0].toLowerCase()
            if (language === "pt" || language === "en")
                return language
        }
        return "en"
    }
    readonly property var dateLocale: Qt.locale(localeName("LC_TIME"))
    readonly property var portuguese: ({
        "%1 items already exist in this folder.": "%1 itens já existem nesta pasta.",
        "%1 remaining": "%1 restantes",
        "%1 until full": "%1 até à carga completa",
        "%1: %2 of %3": "%1: %2 de %3",
        "(+%1 more)": "(+%1)",
        "A folder can't be replaced by something inside it.": "Uma pasta não pode ser substituída por algo que está dentro dela.",
        "Advanced settings": "Definições avançadas",
        "Always use for %1 files": "Usar sempre para ficheiros %1",
        "Back": "Voltar",
        "Cable unplugged": "Cabo desligado",
        "Cancel": "Cancelar",
        "Cancelled": "Cancelado",
        "Check the Wi-Fi password and try again.": "Confirma a palavra-passe da rede Wi-Fi e tenta novamente.",
        "Connect": "Ligar",
        "Could not connect. Check the network and try again.": "Não foi possível ligar. Verifica a rede e tenta novamente.",
        "Could not disconnect from the network.": "Não foi possível desligar a ligação à rede.",
        "Default": "Predefinida",
        "Disconnect": "Desligar",
        "Eject": "Ejetar",
        "Keep Both": "Manter ambos",
        "Looking for Wi-Fi networks…": "A procurar redes Wi-Fi…",
        "Mount": "Montar",
        "Move or Copy": "Mover ou copiar",
        "NetworkManager unavailable": "NetworkManager indisponível",
        "No Wi-Fi device": "Nenhum adaptador Wi-Fi",
        "No Wi-Fi networks found": "Nenhuma rede Wi-Fi encontrada",
        "No applications open %1 files.": "Nenhuma aplicação abre ficheiros %1.",
        "Only files can be dropped here.": "Só se podem largar ficheiros aqui.",
        "Open With": "Abrir com",
        "Open With…": "Abrir com…",
        "Open network": "Rede aberta",
        "Open “%1” with": "Abrir “%1” com",
        "Please wait…": "Aguarda…",
        "Put Back": "Restaurar",
        "Replace": "Substituir",
        "Replacing deletes what's there now.": "Substituir apaga o que lá está agora.",
        "Saved": "Guardada",
        "Secured": "Protegida",
        "Skip": "Saltar",
        "The application wasn't found.": "A aplicação não foi encontrada.",
        "The connection took too long. Try again.": "A ligação demorou demasiado tempo. Tenta novamente.",
        "There are no files to paste.": "Não há ficheiros para colar.",
        "This network needs an advanced connection profile.": "Esta rede precisa de um perfil de ligação avançado.",
        "Wi-Fi is blocked by a hardware switch": "O Wi-Fi está bloqueado pelo interruptor do equipamento",
        "Wi-Fi is off": "Wi-Fi desligado",
        "Application": "Aplicação",
        "Authentication could not be completed.": "Não foi possível concluir a autenticação.",
        "Authentication is unavailable.": "A autenticação está indisponível.",
        "Balanced": "Equilibrado",
        "Battery": "Bateria",
        "Brightness": "Brilho",
        "Charging": "A carregar",
        "Checking password…": "A verificar a palavra-passe…",
        "Click to configure": "Clicar para configurar",
        "Click to switch time format": "Clica para alternar o formato da hora",
        "Color intensity": "Intensidade da cor",
        "Confirm restart": "Confirmar reinício",
        "Confirm shutdown": "Confirmar encerramento",
        "Control Center": "Centro de controlo",
        "Controls": "Controlos",
        "Could not save dock pins.": "Não foi possível guardar as aplicações fixadas.",
        "Could not update wallpaper.": "Não foi possível atualizar o fundo.",
        "Enter password": "Introduzir palavra-passe",
        "Fully charged": "Carga completa",
        "Home": "Pasta pessoal",
        "Lock screen": "Bloquear ecrã",
        "Log out": "Terminar sessão",
        "Mute": "Silenciar",
        "Network": "Rede",
        "Niri disconnected": "Ligação ao Niri interrompida",
        "No images in this folder": "Não há imagens nesta pasta",
        "No matching applications": "Nenhuma aplicação encontrada",
        "No open applications": "Nenhuma aplicação aberta",
        "On battery": "Em bateria",
        "Open new instance": "Abrir nova instância",
        "Overview": "Visão geral",
        "Password not accepted.": "Palavra-passe incorreta.",
        "Performance": "Desempenho",
        "Pin to Dock": "Fixar no dock",
        "Plugged in": "Ligado à corrente",
        "Power Mode": "Modo de energia",
        "Power saver": "Poupança de energia",
        "Restart": "Reiniciar",
        "Search": "Pesquisar",
        "Search applications": "Pesquisar aplicações",
        "Session": "Sessão",
        "Shut down": "Desligar",
        "Suspend": "Suspender",
        "The authentication request could not be completed.": "Não foi possível concluir o pedido de autenticação.",
        "Unavailable": "Indisponível",
        "Unlock": "Desbloquear",
        "Unmute": "Reativar som",
        "Unpin from Dock": "Desafixar do dock",
        "Untitled window": "Janela sem título",
        "Up": "Pasta acima",
        "Updating wallpaper settings…": "A atualizar o fundo…",
        "User": "Utilizador",
        "Volume": "Volume",
        "Volume unavailable": "Volume indisponível",
        "Volume · Muted": "Volume · Silenciado",
        "Muted": "Silenciado",
        "Assistant": "Assistente",
        "Model": "Modelo",
        "Stop": "Parar",
        "Ollama is running": "O Ollama está ativo",
        "Ollama is not running": "O Ollama não está ativo",
        "Ask the AI...": "Pergunta à IA...",
        "Generating... (Esc to stop)": "A gerar... (Esc para parar)",
        "Chat with a model running on this computer.": "Conversa com um modelo que corre neste computador.",
        "+ install new model...": "+ instalar novo modelo...",
        "suggested models: %1": "modelos sugeridos: %1",
        "model-name:tag (suggested for this machine: %1)": "nome-do-modelo:tag (sugerido para este computador: %1)",
        "model-name:tag (e.g. llama3.2:3b)": "nome-do-modelo:tag (por exemplo, llama3.2:3b)",
        "GPU %1 %2 (%3 GB VRAM)": "GPU %1 %2 (%3 GB de VRAM)",
        "Dedicated GPU: %1": "GPU dedicada: %1",
        "No dedicated GPU detected — %1 GB RAM": "Sem GPU dedicada — %1 GB de RAM",
        "No models installed — auto-downloading '%1'. Click Cancel to stop.": "Nenhum modelo instalado — a transferir '%1' automaticamente. Clica em Cancelar para parar.",
        "Installing '%1'...": "A instalar '%1'...",
        "Installing '%1': %2": "A instalar '%1': %2",
        "Installing '%1': %2 (%3%)": "A instalar '%1': %2 (%3%)",
        "Error installing '%1': %2": "Erro ao instalar '%1': %2",
        "Cancelled installing '%1'.": "Instalação de '%1' cancelada.",
        "'%1' installed successfully.": "'%1' instalado com sucesso.",
        "Failed to install '%1' (curl exit code %2)": "Não foi possível instalar '%1' (código de saída do curl: %2)",
        "[model error: %1]": "[erro do modelo: %1]",
        "[stopped]": "[parado]",
        "[Ollama is not running. Start the ollama service and try again.]": "[O Ollama não está ativo. Inicia o serviço ollama e tenta novamente.]",
        "[Ollama took too long to respond — timeout]": "[O Ollama demorou demasiado a responder — tempo esgotado]",
        "[no response from Ollama — curl exit code: %1]": "[sem resposta do Ollama — código de saída do curl: %1]",
        "%1 available": "%1 disponíveis",
        "%1 bytes": "%1 bytes",
        "%1 item(s) copied": "%1 item(s) copiado(s)",
        "%1 item(s) ready to move": "%1 item(s) pronto(s) a mover",
        "%1 items": "%1 itens",
        "%1 of %2 selected": "%1 de %2 selecionados",
        "%1 to copy": "%1 para copiar",
        "%1 to move": "%1 para mover",
        "A folder can't be copied or moved into itself.": "Não é possível copiar ou mover uma pasta para dentro de si própria.",
        "An item with that name already exists.": "Já existe um item com esse nome.",
        "Bookmarks": "Marcadores",
        "Computer": "Computador",
        "Copy": "Copiar",
        "Copy Path": "Copiar caminho",
        "Create": "Criar",
        "Cut": "Cortar",
        "Date Modified": "Data de modificação",
        "Delete": "Apagar",
        "Delete Permanently…": "Apagar definitivamente…",
        "Devices": "Dispositivos",
        "Empty Trash": "Esvaziar lixo",
        "Enclosing Folder": "Pasta acima",
        "Favorites": "Favoritos",
        "Files": "Ficheiros",
        "Folder not found: %1": "Pasta não encontrada: %1",
        "Forward": "Avançar",
        "Icons": "Ícones",
        "List": "Lista",
        "Locations": "Locais",
        "Move": "Mover",
        "Move to Trash": "Mover para o lixo",
        "Name": "Nome",
        "New Folder": "Nova pasta",
        "No results": "Sem resultados",
        "Open": "Abrir",
        "Open Terminal Here": "Abrir terminal aqui",
        "Paste": "Colar",
        "Permanently delete %1 items? This can't be undone.": "Apagar definitivamente %1 itens? Não é possível anular.",
        "Permanently delete all items in the Trash?": "Apagar definitivamente todos os itens do lixo?",
        "Permanently delete “%1”? This can't be undone.": "Apagar definitivamente “%1”? Não é possível anular.",
        "Rename": "Mudar o nome",
        "Rename…": "Mudar o nome…",
        "Reverse Order": "Ordem inversa",
        "Show Hidden Files": "Mostrar ficheiros ocultos",
        "Size": "Tamanho",
        "Sort by Date Modified": "Ordenar por data de modificação",
        "Sort by Kind": "Ordenar por tipo",
        "Sort by Name": "Ordenar por nome",
        "Sort by Size": "Ordenar por tamanho",
        "This folder is empty": "Esta pasta está vazia",
        "Trash": "Lixo",
        "Use a name without \"/\".": "Usa um nome sem \"/\".",
        "View Options": "Opções de visualização",
        "Launchpad": "Launchpad",
        "Page %1": "Página %1",
        "%1 kept": "%1 guardadas",
        "%1 min": "%1 min",
        "%1 unread notifications": "%1 notificações por ler",
        "Banners are silenced, except urgent ones": "Avisos silenciados, exceto os urgentes",
        "Clear": "Limpar",
        "Clear All": "Limpar tudo",
        "Click for Notification Center, right-click to switch time format": "Clica para abrir a Central de Notificações; clique direito para alternar o formato da hora",
        "Do Not Disturb": "Não incomodar",
        "No Notifications": "Sem notificações",
        "None": "Nenhuma",
        "Notifications": "Notificações",
        "Off": "Desligado",
        "On": "Ligado",
        "now": "agora",
        "Bluetooth is blocked by a hardware or software switch": "O Bluetooth está bloqueado por um interruptor de hardware ou software",
        "Bluetooth is off": "Bluetooth desligado",
        "Connected": "Ligado",
        "Connecting…": "A ligar…",
        "Disconnecting…": "A desligar…",
        "Forget This Device": "Esquecer este dispositivo",
        "My Devices": "Os meus dispositivos",
        "Nearby Devices": "Dispositivos próximos",
        "Next": "Seguinte",
        "No Bluetooth adapter": "Nenhum adaptador Bluetooth",
        "Not Playing": "Nada a tocar",
        "Not connected": "Não ligado",
        "Not paired": "Não emparelhado",
        "Now Playing": "A tocar agora",
        "Pair": "Emparelhar",
        "Pairing…": "A emparelhar…",
        "Pause": "Pausa",
        "Play": "Reproduzir",
        "Playback position": "Posição da reprodução",
        "Previous": "Anterior",
        "Put the device in pairing mode to see it here.": "Põe o dispositivo em modo de emparelhamento para o veres aqui.",
        "Searching…": "A procurar…",
        "Close": "Fechar",
        "Modified %1": "Modificado: %1",
        "Open with Default App": "Abrir com a app predefinida",
        "Actions": "Ações",
        "Applications": "Aplicações",
        "Calculator": "Calculadora",
        "Press Enter to copy": "Enter para copiar",
        "Search apps, files, or calculate": "Pesquisar apps, ficheiros ou fazer contas",
        "Wallpaper": "Fundo",
        "Window": "Janela",
        "asleep": "Em suspensão",
        "connected": "Ligada",
        "connected (local only)": "Ligação local",
        "connected (site only)": "Ligação à rede",
        "connecting": "A ligar",
        "disconnected": "Desligada",
        "disconnecting": "A desligar",
        "unknown": "Desconhecida",
        "“%1” already exists in this folder.": "“%1” já existe nesta pasta."
    })

    function localeName(category: string): string {
        const override = normalize(Quickshell.env("PMMAC_LOCALE"))
        if (override)
            return override
        const values = [Quickshell.env("LC_ALL"), Quickshell.env(category), Quickshell.env("LANG")]
        // A POSIX locale can be inherited from a terminal or supervisor.
        // Prefer an explicit regional setting when one is also available.
        for (const value of values) {
            const name = normalize(value)
            if (name && name !== "C" && name !== "POSIX")
                return name
        }
        return "C"
    }

    function normalize(value): string {
        return String(value || "").split(/[.@]/)[0].replace(/-/g, "_")
    }

    function tr(message: string): string {
        return messageLanguage === "pt" ? portuguese[message] ?? message : message
    }

    function clock(value: date, mode: string): string {
        if (mode === "12")
            return Qt.locale("C").toString(value, "h:mm AP")
        if (mode === "24")
            return dateLocale.toString(value, "HH:mm")
        return dateLocale.toString(value, dateLocale.timeFormat(Locale.ShortFormat))
    }

    function day(value: date, compact: bool): string {
        const portugueseDate = dateLocale.name.split("_")[0] === "pt"
        const pattern = portugueseDate
            ? (compact ? "ddd, d MMM" : "dddd, d 'de' MMMM")
            : (compact ? "ddd d MMM" : "dddd, d MMMM")
        return dateLocale.toString(value, pattern)
    }
}
