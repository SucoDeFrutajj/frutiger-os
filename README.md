# Frutiger OS

Debian 13 + XFCE leve com visual Frutiger Aero (Windows 7 / Aqua), para PCs antigos.

## Instalar em um Debian 13 mínimo
    su -   (ou sudo -i)
    bash frutiger-os.sh

## Atualizar depois
    frutiger-update

Para publicar uma melhoria: edite `frutiger-os.sh` e aumente o número em `VERSION`.

## Novidades
- **v3**: tecla Windows abre o Iniciar, botão direito na área de trabalho → *Trocar papel de parede*, barra de tarefas Aero com brilho, botão Iniciar em esfera, efeito vidro experimental (`frutiger-glass`) e otimizações extras (noatime, BFQ no HDD, journal limitado, serviços desnecessários desligados).
- **v2**: app *Papéis de parede* (6 papéis Frutiger Aero + escolher arquivo), app *Informações do Sistema*
  (CPU, RAM, GPU, temperatura) e *Loja Frutiger* (instala/remove aplicativos). Tudo no menu Iniciar.
- **v1**: instalação base (XFCE, tema Windows 7 Aero, otimizações, Chromium, mpv, LibreOffice).
