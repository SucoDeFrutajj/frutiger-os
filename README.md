# Frutiger OS

Debian 13 + XFCE leve com visual Frutiger Aero (Windows 7 / Aqua), para PCs antigos.

## Instalar em um Debian 13 mínimo
    su -   (ou sudo -i)
    bash frutiger-os.sh

## Atualizar depois
    frutiger-update

Para publicar uma melhoria: edite `frutiger-os.sh` e aumente o número em `VERSION`.

## Novidades
- **v9**: Central Frutiger, wallpapers ampliados com super-resolução, firmware de Wi-Fi, firewall e atualizações de segurança automáticas, modo bateria automático, alerta de temperatura, protetor de tela de bolhas, terminal azul, apps essenciais (editor, visualizador de imagens, prints, bateria, brilho, USB) e aviso de nova versão.
- **v8**: som de inicialização mais confiável (instala alsa-utils, tira do mudo na primeira vez, grava log em `~/.cache/frutiger-startup-sound.log`; `frutiger-startup-sound play` testa na hora).
- **v7**: 5 papéis de parede novos (Aurora Vista, Laranja globo/bolhas, Cidade verde, Colina) ampliados para 1920x1080.
- **v6**: tela de carregamento com bolhas (Plymouth) e boot silencioso; correção da aplicação do papel de parede (todos os monitores); `frutiger-splash graphics on|off` para placas de vídeo antigas.
- **v5**: nova *Loja Frutiger* (cartões, categorias, busca, instalação com barra de progresso e senha no próprio app, aba de atualizações do sistema, busca em todo o Debian). Abre na hora: as consultas ao apt rodam em segundo plano.
- **v4**: 4 papéis de parede novos (Cidade Aero dia/noite, Bolhas de vidro, Ondas Aurora), o app de papéis de parede lê a pasta `Imagens/Wallpapers` do usuário, e som de inicialização (`frutiger-startup-sound off` desliga).
- **v3**: tecla Windows abre o Iniciar, botão direito na área de trabalho → *Trocar papel de parede*, barra de tarefas Aero com brilho, botão Iniciar em esfera, efeito vidro experimental (`frutiger-glass`) e otimizações extras (noatime, BFQ no HDD, journal limitado, serviços desnecessários desligados).
- **v2**: app *Papéis de parede* (6 papéis Frutiger Aero + escolher arquivo), app *Informações do Sistema*
  (CPU, RAM, GPU, temperatura) e *Loja Frutiger* (instala/remove aplicativos). Tudo no menu Iniciar.
- **v1**: instalação base (XFCE, tema Windows 7 Aero, otimizações, Chromium, mpv, LibreOffice).
