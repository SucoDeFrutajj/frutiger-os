#!/usr/bin/env bash
# =============================================================================
# frutiger-os.sh
# Debian 13 (trixie) mínimo  ->  XFCE4 ultra leve com visual Frutiger Aero   [v3]
# Alvo: notebook antigo (Pentium Dual-Core, 4 GB RAM, GPU SiS)
#
# Uso:  sudo bash frutiger-os.sh
# Log:  /var/log/frutiger-os.log
# =============================================================================
set -Eeuo pipefail

# ----------------------------- CONFIGURAÇÃO ----------------------------------
# Tema GTK + xfwm4 estilo Windows 7 Aero (tentados em ordem; se todos falharem,
# o script usa Greybird + CSS glossy próprio, sem quebrar nada).
THEME_URLS=(
  "https://github.com/B00merang-Project/Windows-7/archive/refs/heads/master.zip"
  "https://codeload.github.com/B00merang-Project/Windows-7/zip/refs/heads/master"
)
THEME_DIR_NAME="Windows-7-Aero"

# Ícones glossy/detalhados da era Vista/7 (pacote do apt, sem depender de URL)
ICON_PKG="oxygen-icon-theme"
ICON_THEME="oxygen"

# Papel de parede: por padrão é GERADO localmente (SVG -> PNG 1920x1080).
# Se quiser uma imagem sua, coloque a URL aqui (jpg/png):
WALLPAPER_URL=""

# Extensões do Chromium (ID;update-url). Confira os IDs na Chrome Web Store.
# OBS: o uBlock Origin "clássico" (Manifest V2) não funciona mais no Chromium
# atual; por isso uso o uBlock Origin Lite (MV3).
UBLOCK_ID="ddkjiahejlhfcafbddmgiahcphecmpfh"     # uBlock Origin Lite
H264_ID="omkfmpieigblcllmkgbrxgdlfnfdnnng"       # enhanced-h264ify
CRX_UPDATE_URL="https://clients2.google.com/service/update2/crx"
# -----------------------------------------------------------------------------

LOG=/var/log/frutiger-os.log
WALLPAPER=/usr/share/backgrounds/frutiger-aero.png
STAGE="$(mktemp -d /tmp/frutiger-stage.XXXXXX)"
WORK="$(mktemp -d /tmp/frutiger-work.XXXXXX)"

[[ $EUID -eq 0 ]] || { echo "Execute como root: sudo bash $0" >&2; exit 1; }

exec > >(tee -a "$LOG") 2>&1
trap 'echo "[ERRO] linha $LINENO: $BASH_COMMAND" >&2' ERR
trap 'rm -rf "$STAGE" "$WORK"' EXIT

log()  { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[AVISO] %s\033[0m\n' "$*" >&2; }

export DEBIAN_FRONTEND=noninteractive
APT=(apt-get -y --no-install-recommends
     -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold
     -o DPkg::Lock::Timeout=180)
apt_install() { "${APT[@]}" install "$@"; }
# tenta cada alternativa até uma instalar; nunca derruba o script
apt_try() {
  local p
  for p in "$@"; do
    if "${APT[@]}" install "$p"; then return 0; fi
  done
  warn "Nenhuma alternativa instalada: $*"
  return 0
}

# set_kv arquivo chave valor  (formato chave=valor, descomenta se preciso)
set_kv() {
  local f=$1 k=$2 v=$3
  touch "$f"
  if grep -Eq "^[#[:space:]]*${k}=" "$f"; then
    sed -Ei "s|^[#[:space:]]*${k}=.*|${k}=${v}|" "$f"
  else
    echo "${k}=${v}" >> "$f"
  fi
}

# --------------------------- 0. PRÉ-CHECAGENS ---------------------------------
log "Verificando sistema"
. /etc/os-release
if [[ "${VERSION_ID:-}" != "13" ]]; then
  warn "Este script foi feito para Debian 13; detectado: ${PRETTY_NAME:-desconhecido}. Continuando."
fi
if ! ping -c1 -W3 deb.debian.org >/dev/null 2>&1; then
  warn "Sem resposta de deb.debian.org (ping). Se o apt falhar, verifique a rede."
fi

TARGET_USER="${SUDO_USER:-}"
if [[ -z $TARGET_USER || $TARGET_USER == root ]]; then
  TARGET_USER="$(awk -F: '$3>=1000 && $3<65534 {print $1; exit}' /etc/passwd)"
fi
TARGET_HOME=""
if [[ -n $TARGET_USER ]]; then
  TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
  log "Usuário-alvo: $TARGET_USER ($TARGET_HOME)"
else
  warn "Nenhum usuário comum encontrado; configurações vão só para /etc/skel."
fi

# --------------------- 1. XFCE4 MÍNIMO + XORG + ÁUDIO -------------------------
log "Atualizando índices do apt"
apt-get update -o DPkg::Lock::Timeout=180 || true
# Se o apt não enxerga nenhum pacote (repositórios ausentes/quebrados), corrige sozinho
if ! apt-cache policy xfwm4 2>/dev/null | grep -Eq 'Candidate: [0-9]|Candidato: [0-9]'; then
  warn "Nenhum pacote encontrado; recriando /etc/apt/sources.list com os espelhos oficiais."
  [[ -f /etc/apt/sources.list ]] && cp -a /etc/apt/sources.list /etc/apt/sources.list.bak-frutiger
  cat > /etc/apt/sources.list <<'EOS'
deb http://deb.debian.org/debian trixie main contrib non-free non-free-firmware
deb http://deb.debian.org/debian trixie-updates main contrib non-free non-free-firmware
deb http://security.debian.org/debian-security trixie-security main contrib non-free non-free-firmware
EOS
  apt-get update -o DPkg::Lock::Timeout=180
fi

log "Instalando XFCE4 minimal, LightDM, rede e áudio"
apt_install \
  ca-certificates curl unzip zip pciutils \
  xserver-xorg-core xserver-xorg-input-libinput \
  xserver-xorg-video-vesa xserver-xorg-video-fbdev \
  x11-xserver-utils x11-utils xauth libgl1-mesa-dri \
  xfwm4 xfce4-panel xfce4-session xfce4-settings xfdesktop4 \
  thunar xfce4-terminal \
  lightdm lightdm-gtk-greeter libpam-systemd \
  network-manager network-manager-gnome \
  pulseaudio pulseaudio-utils pavucontrol \
  xfce4-whiskermenu-plugin xfce4-pulseaudio-plugin xfce4-notifyd \
  dbus-x11 dbus-user-session polkitd gvfs \
  xdg-utils xdg-user-dirs shared-mime-info librsvg2-common librsvg2-bin \
  adwaita-icon-theme greybird-gtk-theme \
  fonts-open-sans fonts-dejavu-core fonts-liberation2

# Driver SiS (pode não existir no repositório; vesa/fbdev ficam de reserva)
log "Tentando driver Xorg SiS"
if ! "${APT[@]}" install xserver-xorg-video-sis; then
  warn "xserver-xorg-video-sis indisponível; usando vesa/fbdev (funciona, só sem aceleração)."
fi

log "Utilitários: monitoramento e sincronização de hora"
apt_try htop
apt_try lm-sensors
apt_try systemd-timesyncd

log "Instalando ícones: $ICON_PKG"
apt_try "$ICON_PKG" tango-icon-theme
if [[ ! -d /usr/share/icons/$ICON_THEME ]]; then
  warn "Tema de ícones $ICON_THEME ausente; usando Adwaita."
  ICON_THEME="Adwaita"
fi

# ---------------- 2. TEMA GTK / XFWM4 (WINDOWS 7 AERO) -----------------------
log "Baixando tema GTK/Xfwm4 estilo Windows 7 Aero"
GTK_THEME="Greybird"
XFWM_THEME="Greybird"
USE_CSS_OVERLAY=1

for url in "${THEME_URLS[@]}"; do
  rm -rf "$WORK/theme"; mkdir -p "$WORK/theme"
  if curl -fsSL --retry 3 --connect-timeout 15 -o "$WORK/theme.zip" "$url" \
     && unzip -q -o "$WORK/theme.zip" -d "$WORK/theme"; then
    src="$(find "$WORK/theme" -maxdepth 3 -type d -name 'gtk-3.0' -printf '%h\n' | head -n1 || true)"
    if [[ -n $src ]]; then
      rm -rf "/usr/share/themes/$THEME_DIR_NAME"
      mkdir -p "/usr/share/themes/$THEME_DIR_NAME"
      cp -a "$src"/. "/usr/share/themes/$THEME_DIR_NAME"/
      if [[ ! -f /usr/share/themes/$THEME_DIR_NAME/index.theme ]]; then
        cat > "/usr/share/themes/$THEME_DIR_NAME/index.theme" <<EOF
[Desktop Entry]
Type=X-GNOME-Metatheme
Name=$THEME_DIR_NAME
Comment=Windows 7 Aero
[X-GNOME-Metatheme]
GtkTheme=$THEME_DIR_NAME
MetacityTheme=$THEME_DIR_NAME
EOF
      fi
      GTK_THEME="$THEME_DIR_NAME"
      USE_CSS_OVERLAY=0
      if [[ -f /usr/share/themes/$THEME_DIR_NAME/xfwm4/themerc ]]; then
        XFWM_THEME="$THEME_DIR_NAME"
      else
        warn "O tema baixado não traz xfwm4; bordas de janela usarão Greybird."
      fi
      log "Tema instalado: $THEME_DIR_NAME (xfwm4: $XFWM_THEME)"
      break
    fi
  fi
  warn "Falha ao obter/extrair tema de $url"
done
if [[ $GTK_THEME == Greybird ]]; then
  warn "Usando Greybird + CSS glossy próprio (visual Frutiger aproximado)."
fi

# ------------------- 2b. PAPEL DE PAREDE FRUTIGER AERO -----------------------
log "Preparando papel de parede"
mkdir -p /usr/share/backgrounds
WP_TEMPLATE="$WORK/template.svg"
cat > "$WP_TEMPLATE" <<'SVGEOF'
<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080" viewBox="0 0 1920 1080">
<defs>
  <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="@SKY0@"/>
    <stop offset="0.42" stop-color="@SKY1@"/>
    <stop offset="0.6" stop-color="@SKY2@"/>
    <stop offset="1" stop-color="@SKY3@"/>
  </linearGradient>
  <linearGradient id="sea" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="@SEA0@"/>
    <stop offset="0.45" stop-color="@SEA1@"/>
    <stop offset="1" stop-color="@SEA2@"/>
  </linearGradient>
  <linearGradient id="grass" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="@GRASS0@"/>
    <stop offset="0.5" stop-color="@GRASS1@"/>
    <stop offset="1" stop-color="@GRASS2@"/>
  </linearGradient>
  <linearGradient id="grass2" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#ffffff" stop-opacity=".55"/>
    <stop offset="1" stop-color="@GRASS0@" stop-opacity="0"/>
  </linearGradient>
  <radialGradient id="sun" cx="0.5" cy="0.5" r="0.5">
    <stop offset="0" stop-color="#ffffff" stop-opacity="1"/>
    <stop offset="0.25" stop-color="#f4fdff" stop-opacity=".7"/>
    <stop offset="1" stop-color="#ffffff" stop-opacity="0"/>
  </radialGradient>
  <radialGradient id="bubble" cx="0.4" cy="0.35" r="0.75">
    <stop offset="0" stop-color="#ffffff" stop-opacity=".55"/>
    <stop offset="0.55" stop-color="#bff3ff" stop-opacity=".12"/>
    <stop offset="0.85" stop-color="#7fe0ff" stop-opacity=".25"/>
    <stop offset="1" stop-color="#ffffff" stop-opacity=".7"/>
  </radialGradient>
  <linearGradient id="ray" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#ffffff" stop-opacity=".55"/>
    <stop offset="1" stop-color="#ffffff" stop-opacity="0"/>
  </linearGradient>
  <filter id="b40" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="40"/></filter>
  <filter id="b14" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="14"/></filter>
  <filter id="b4"  x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="4"/></filter>
</defs>

<rect width="1920" height="1080" fill="url(#sky)"/>
<circle cx="@SUNX@" cy="@SUNY@" r="560" fill="url(#sun)"/>

<g filter="url(#b40)" opacity=".5">
  <polygon points="@SUNX@,@SUNY@ 600,-80 880,-80"  fill="url(#ray)"/>
  <polygon points="@SUNX@,@SUNY@ 1000,-80 1180,-80" fill="url(#ray)"/>
  <polygon points="@SUNX@,@SUNY@ 1500,-80 1760,-80" fill="url(#ray)"/>
  <polygon points="@SUNX@,@SUNY@ -100,500 -100,260" fill="url(#ray)"/>
</g>

<g filter="url(#b14)" fill="#ffffff" opacity="@CLOUD@">
  <ellipse cx="380" cy="170" rx="260" ry="44"/>
  <ellipse cx="520" cy="140" rx="180" ry="48"/>
  <ellipse cx="1180" cy="120" rx="300" ry="40"/>
  <ellipse cx="1500" cy="190" rx="220" ry="36"/>
  <ellipse cx="800" cy="380" rx="320" ry="34"/>
  <ellipse cx="1650" cy="420" rx="260" ry="30"/>
</g>

<rect x="0" y="640" width="1920" height="440" fill="url(#sea)"/>
<rect x="0" y="628" width="1920" height="26" fill="#ffffff" opacity=".8" filter="url(#b14)"/>
<ellipse cx="@SUNX@" cy="730" rx="190" ry="90" fill="#ffffff" opacity=".6" filter="url(#b40)"/>

<g fill="none" stroke="#ffffff" stroke-linecap="round" opacity=".38">
  <path d="M-20 700 C 200 680 400 720 620 700 S 1000 680 1200 705 S 1700 725 1940 700" stroke-width="3"/>
  <path d="M-20 780 C 260 750 480 810 760 785 S 1220 750 1500 790 S 1800 800 1940 780" stroke-width="4"/>
  <path d="M-20 880 C 300 850 560 910 880 885 S 1380 850 1640 895 S 1860 905 1940 880" stroke-width="5"/>
  <path d="M-20 980 C 320 950 640 1010 960 985 S 1480 955 1720 995 S 1880 1005 1940 980" stroke-width="6"/>
</g>

<path d="M1480 650 C 1560 600 1700 596 1780 640 C 1840 640 1900 648 1940 660 L1940 660 C 1800 668 1600 668 1480 650 Z" fill="@GRASS1@" opacity=".85"/>
<path d="M-10 690 C 230 590 520 630 770 760 C 900 830 1000 980 1100 1090 L-10 1090 Z" fill="url(#grass)"/>
<path d="M-10 700 C 230 610 500 650 740 770 C 560 700 300 670 -10 760 Z" fill="url(#grass2)"/>
<ellipse cx="380" cy="1010" rx="420" ry="60" fill="#000000" opacity=".18" filter="url(#b14)"/>

<g>
SVGEOF

# render_wp SAIDA SKY0 SKY1 SKY2 SKY3 SEA0 SEA1 SEA2 GRASS0 GRASS1 GRASS2 SUNX SUNY CLOUD NBOLHAS SEED
render_wp() {
  local out=$1 svg="$WORK/last.svg"
  sed -e "s|@SKY0@|#$2|g" -e "s|@SKY1@|#$3|g" -e "s|@SKY2@|#$4|g" -e "s|@SKY3@|#$5|g" \
      -e "s|@SEA0@|#$6|g" -e "s|@SEA1@|#$7|g" -e "s|@SEA2@|#$8|g" \
      -e "s|@GRASS0@|#$9|g" -e "s|@GRASS1@|#${10}|g" -e "s|@GRASS2@|#${11}|g" \
      -e "s|@SUNX@|${12}|g" -e "s|@SUNY@|${13}|g" -e "s|@CLOUD@|${14}|g" \
      "$WP_TEMPLATE" > "$svg"
  awk -v n="${15}" -v seed="${16}" 'BEGIN{ srand(seed);
    for(i=0;i<n;i++){ cx=rand()*1920; cy=180+rand()*880; r=8+(rand()^2.2)*105;
      printf "<g><circle cx=\"%.1f\" cy=\"%.1f\" r=\"%.1f\" fill=\"url(#bubble)\" stroke=\"#ffffff\" stroke-opacity=\".65\" stroke-width=\"2\"/>", cx,cy,r;
      printf "<ellipse cx=\"%.1f\" cy=\"%.1f\" rx=\"%.1f\" ry=\"%.1f\" fill=\"#ffffff\" opacity=\".75\" filter=\"url(#b4)\"/></g>\n", cx-r*0.3, cy-r*0.5, r*0.38, r*0.17 } }' >> "$svg"
  printf '</g>\n</svg>\n' >> "$svg"
  command -v rsvg-convert >/dev/null 2>&1 && rsvg-convert -w 1920 -h 1080 -o "$out" "$svg"
}

# papel de parede padrão (Aqua)
gen_wallpaper() {
  if render_wp "$WALLPAPER" 0b5fc4 3ba6ee b6ecff eafcff 9af0ff 2bbfea 0876c0 9cf05a 3fbf33 157d2a 1380 300 .92 34 20; then
    return 0
  fi
  cp "$WORK/last.svg" /usr/share/backgrounds/frutiger-aero.svg
  return 1
}

# pacote extra de papéis de parede (trocáveis pelo app "Papéis de parede")
gen_wallpaper_pack() {
  local B=/usr/share/backgrounds
  render_wp $B/frutiger-por-do-sol.png 1b2f8a ff8c5a ffd29a fff1d6 ffd7a8 3fb0e0 0b62a8 8be04a 36b030 12701f 1280 585 .85 26 7 || warn "Falhou: por-do-sol"
  render_wp $B/frutiger-folha.png      06a3a0 5fd8c4 c8f7e0 f0fff6 b5ffd8 3fd3b0 0a8f88 c4ff5a 5bd63a 1a8a2c 700 260 .9 30 3  || warn "Falhou: folha"
  render_wp $B/frutiger-noite.png      040b30 0a2f7a 2f7fcf 8fc8f0 6fb7ff 1f6fc8 06306e 4cae3a 1f7a2a 0a4018 1500 220 .35 40 11 || warn "Falhou: noite"
  render_wp $B/frutiger-bolhas.png     1f9bf0 6fd0ff d2f6ff f4feff c2fbff 4fd8f5 1a9bd8 b6f76a 53d03a 1b8b2e 960 200 .95 90 5 || warn "Falhou: bolhas"
  render_wp $B/frutiger-mar-calmo.png  3d8fd8 8fd0f5 dff5ff ffffff a8ecff 55cdf0 1690d0 b0f06a 4cc43a 1a8429 1500 330 .9 10 2  || warn "Falhou: mar-calmo"
}

if [[ -n $WALLPAPER_URL ]] && curl -fsSL --retry 3 -o "$WORK/wp.img" "$WALLPAPER_URL"; then
  cp "$WORK/wp.img" "$WALLPAPER"
elif ! gen_wallpaper; then
  warn "Não consegui gerar PNG; usando o SVG como papel de parede."
  WALLPAPER=/usr/share/backgrounds/frutiger-aero.svg
fi
gen_wallpaper_pack
chmod 755 /usr/share/backgrounds
chmod 644 /usr/share/backgrounds/frutiger-* 2>/dev/null || true

# --------------------- 2c. CONFIGURAÇÕES (STAGING) ----------------------------
log "Gerando configurações do XFCE (painel estilo Windows 7)"
XC="$STAGE/.config/xfce4/xfconf/xfce-perchannel-xml"
mkdir -p "$XC" "$STAGE/.config/xfce4/panel" "$STAGE/.config/gtk-3.0" "$STAGE/.config/autostart"

# --- xfwm4: sem compositor, botões à direita, título à esquerda
cat > "$XC/xfwm4.xml" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="theme" type="string" value="$XFWM_THEME"/>
    <property name="use_compositing" type="bool" value="false"/>
    <property name="button_layout" type="string" value="|HMC"/>
    <property name="title_alignment" type="string" value="left"/>
    <property name="title_font" type="string" value="Open Sans Bold 10"/>
    <property name="show_dock_shadow" type="bool" value="false"/>
    <property name="show_frame_shadow" type="bool" value="false"/>
    <property name="show_popup_shadow" type="bool" value="false"/>
    <property name="workspace_count" type="int" value="1"/>
    <property name="snap_to_border" type="bool" value="true"/>
    <property name="double_click_action" type="string" value="maximize"/>
  </property>
</channel>
EOF

# --- aparência GTK, ícones, fontes
cat > "$XC/xsettings.xml" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="$GTK_THEME"/>
    <property name="IconThemeName" type="string" value="$ICON_THEME"/>
    <property name="EnableEventSounds" type="bool" value="false"/>
    <property name="EnableInputFeedbackSounds" type="bool" value="false"/>
  </property>
  <property name="Gtk" type="empty">
    <property name="FontName" type="string" value="Open Sans 10"/>
    <property name="MonospaceFontName" type="string" value="DejaVu Sans Mono 10"/>
    <property name="CursorThemeName" type="string" value="Adwaita"/>
    <property name="ToolbarStyle" type="string" value="icons"/>
  </property>
  <property name="Xft" type="empty">
    <property name="Antialias" type="int" value="1"/>
    <property name="Hinting" type="int" value="1"/>
    <property name="HintStyle" type="string" value="hintslight"/>
    <property name="RGBA" type="string" value="rgb"/>
  </property>
</channel>
EOF

# --- sessão leve
cat > "$XC/xfce4-session.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-session" version="1.0">
  <property name="general" type="empty">
    <property name="SaveOnExit" type="bool" value="false"/>
  </property>
  <property name="startup" type="empty">
    <property name="ssh-agent" type="empty">
      <property name="enabled" type="bool" value="false"/>
    </property>
  </property>
</channel>
EOF

# --- desktop: papel de parede em vários nomes de monitor possíveis
{
  echo '<?xml version="1.0" encoding="UTF-8"?>'
  echo '<channel name="xfce4-desktop" version="1.0">'
  echo '  <property name="backdrop" type="empty">'
  echo '    <property name="screen0" type="empty">'
  for m in monitor0 monitor1 monitorLVDS1 monitorLVDS-1 monitorLVDS monitorVGA1 monitorVGA-1 monitorVGA \
           monitorHDMI1 monitorHDMI-1 monitorCRT1 monitorCRT2 monitorLCD monitoreDP1 monitoreDP-1; do
    cat <<EOF
      <property name="$m" type="empty">
        <property name="workspace0" type="empty">
          <property name="color-style" type="int" value="0"/>
          <property name="image-style" type="int" value="5"/>
          <property name="last-image" type="string" value="$WALLPAPER"/>
        </property>
      </property>
EOF
  done
  echo '    </property>'
  echo '  </property>'
  echo '  <property name="desktop-icons" type="empty">'
  echo '    <property name="style" type="int" value="0"/>'
  echo '  </property>'
  echo '</channel>'
} > "$XC/xfce4-desktop.xml"

# --- launchers fixados (estilo barra de tarefas do Windows 7)
mk_launcher() { # id arquivo.desktop
  local id=$1 f=$2 d="$STAGE/.config/xfce4/panel/launcher-$1"
  mkdir -p "$d"
  if [[ -f /usr/share/applications/$f ]]; then
    cp "/usr/share/applications/$f" "$d/$f"
  else
    warn "Launcher $f não encontrado em /usr/share/applications"
  fi
}
mk_launcher 7 chromium.desktop
mk_launcher 8 thunar.desktop
mk_launcher 9 xfce4-terminal.desktop

# --- menu Iniciar (Whisker)
cat > "$STAGE/.config/xfce4/panel/whiskermenu-1.rc" <<'EOF'
favorite-buttons=chromium.desktop,thunar.desktop,xfce4-terminal.desktop,frutiger-store.desktop,frutiger-sysinfo.desktop,frutiger-wallpaper.desktop
button-title=Iniciar
button-icon=frutiger-start
show-button-title=false
show-button-icon=true
menu-width=480
menu-height=520
launcher-show-name=true
launcher-show-description=false
position-search-alternate=true
EOF

# --- painel inferior
cat > "$XC/xfce4-panel.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
  <property name="configver" type="int" value="2"/>
  <property name="panels" type="array">
    <value type="int" value="1"/>
    <property name="panel-1" type="empty">
      <property name="position" type="string" value="p=10;x=0;y=0"/>
      <property name="position-locked" type="bool" value="true"/>
      <property name="length" type="uint" value="100"/>
      <property name="size" type="uint" value="40"/>
      <property name="icon-size" type="uint" value="28"/>
      <property name="background-style" type="uint" value="0"/>
      <property name="plugin-ids" type="array">
        <value type="int" value="1"/>
        <value type="int" value="7"/>
        <value type="int" value="8"/>
        <value type="int" value="9"/>
        <value type="int" value="2"/>
        <value type="int" value="3"/>
        <value type="int" value="4"/>
        <value type="int" value="10"/>
        <value type="int" value="5"/>
        <value type="int" value="6"/>
      </property>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="string" value="whiskermenu"/>
    <property name="plugin-7" type="string" value="launcher">
      <property name="items" type="array"><value type="string" value="chromium.desktop"/></property>
    </property>
    <property name="plugin-8" type="string" value="launcher">
      <property name="items" type="array"><value type="string" value="thunar.desktop"/></property>
    </property>
    <property name="plugin-9" type="string" value="launcher">
      <property name="items" type="array"><value type="string" value="xfce4-terminal.desktop"/></property>
    </property>
    <property name="plugin-2" type="string" value="tasklist">
      <property name="show-labels" type="bool" value="false"/>
      <property name="flat-buttons" type="bool" value="true"/>
      <property name="grouping" type="uint" value="1"/>
      <property name="show-handle" type="bool" value="false"/>
    </property>
    <property name="plugin-3" type="string" value="separator">
      <property name="expand" type="bool" value="true"/>
      <property name="style" type="uint" value="0"/>
    </property>
    <property name="plugin-4" type="string" value="systray">
      <property name="show-frame" type="bool" value="false"/>
    </property>
    <property name="plugin-10" type="string" value="pulseaudio"/>
    <property name="plugin-5" type="string" value="clock">
      <property name="mode" type="uint" value="2"/>
      <property name="digital-layout" type="uint" value="3"/>
      <property name="digital-time-format" type="string" value="%H:%M"/>
      <property name="digital-date-format" type="string" value="%d/%m/%Y"/>
    </property>
    <property name="plugin-6" type="string" value="showdesktop"/>
  </property>
</channel>
EOF

# --- v3: atalhos de teclado (tecla Windows abre o Iniciar), ação do botão direito e barra Aero
mkdir -p "$STAGE/.config/Thunar"
cat > "$XC/xfce4-keyboard-shortcuts.xml" <<'XMLEOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-keyboard-shortcuts" version="1.0">
  <property name="commands" type="empty">
    <property name="custom" type="empty">
      <property name="Super_L" type="string" value="xfce4-popup-whiskermenu"/>
      <property name="Super_R" type="string" value="xfce4-popup-whiskermenu"/>
      <property name="&lt;Super&gt;e" type="string" value="thunar"/>
      <property name="&lt;Primary&gt;&lt;Shift&gt;Escape" type="string" value="xfce4-taskmanager"/>
    </property>
  </property>
  <property name="xfwm4" type="empty">
    <property name="custom" type="empty">
      <property name="&lt;Super&gt;d" type="string" value="show_desktop_key"/>
    </property>
  </property>
</channel>
XMLEOF

# botão direito na área de trabalho -> "Trocar papel de parede" (ação personalizada do Thunar)
cat > "$STAGE/.config/Thunar/uca.xml" <<'XMLEOF'
<?xml version="1.0" encoding="UTF-8"?>
<actions>
<action>
	<icon>preferences-desktop-wallpaper</icon>
	<name>Trocar papel de parede</name>
	<unique-id>1766000000000001</unique-id>
	<command>/usr/local/bin/frutiger-wallpaper</command>
	<description>Escolher outro papel de parede</description>
	<patterns>Desktop;Área de Trabalho;Área de trabalho;Escritorio;Escritório</patterns>
	<directories/>
</action>
</actions>
XMLEOF

# barra de tarefas Aero (sólida por padrão; "frutiger-glass" troca para a versão translúcida)
cat > "$STAGE/.config/gtk-3.0/frutiger-panel-solid.css" <<'CSSEOF'
/* Barra de tarefas estilo Windows 7 / Vista Aero (sem compositor) */
.xfce4-panel.background, #XfcePanelWindow {
  background-image: linear-gradient(to bottom,
    #bfe3f7 0%, #6fb4e3 46%, #2b78bf 50%, #1d5da3 78%, #3b8fd0 100%);
  background-color: #2b78bf;
  border-top: 1px solid #e8f6ff;
  box-shadow: inset 0 1px rgba(255,255,255,.55);
}
.xfce4-panel label { color: #ffffff; text-shadow: 0 1px 2px rgba(0,25,60,.85); }
.xfce4-panel button {
  background-image: none; background-color: transparent;
  border: 1px solid transparent; border-radius: 4px;
  box-shadow: none; padding: 2px 4px; color: #ffffff;
}
.xfce4-panel button:hover {
  background-image: linear-gradient(to bottom,
    rgba(255,255,255,.65) 0%, rgba(255,255,255,.22) 48%,
    rgba(255,255,255,.06) 52%, rgba(255,255,255,.34) 100%);
  border-color: rgba(255,255,255,.75);
  box-shadow: inset 0 0 6px rgba(255,255,255,.45);
}
.xfce4-panel button:checked, .xfce4-panel button:active {
  background-image: linear-gradient(to bottom,
    rgba(255,255,255,.45) 0%, rgba(255,255,255,.15) 48%,
    rgba(0,40,90,.20) 52%, rgba(255,255,255,.25) 100%);
  border-color: rgba(255,255,255,.85);
  box-shadow: inset 0 1px 4px rgba(0,40,90,.55);
}
CSSEOF
cat > "$STAGE/.config/gtk-3.0/frutiger-panel-glass.css" <<'CSSEOF'
/* Barra de tarefas Aero com vidro translúcido (exige compositor) */
.xfce4-panel.background, #XfcePanelWindow {
  background-image: linear-gradient(to bottom,
    rgba(191,227,247,.62) 0%, rgba(111,180,227,.55) 46%, rgba(43,120,191,.55) 50%, rgba(29,93,163,.60) 78%, rgba(59,143,208,.62) 100%);
  background-color: rgba(43,120,191,.35);
  border-top: 1px solid #e8f6ff;
  box-shadow: inset 0 1px rgba(255,255,255,.55);
}
.xfce4-panel label { color: #ffffff; text-shadow: 0 1px 2px rgba(0,25,60,.85); }
.xfce4-panel button {
  background-image: none; background-color: transparent;
  border: 1px solid transparent; border-radius: 4px;
  box-shadow: none; padding: 2px 4px; color: #ffffff;
}
.xfce4-panel button:hover {
  background-image: linear-gradient(to bottom,
    rgba(255,255,255,.65) 0%, rgba(255,255,255,.22) 48%,
    rgba(255,255,255,.06) 52%, rgba(255,255,255,.34) 100%);
  border-color: rgba(255,255,255,.75);
  box-shadow: inset 0 0 6px rgba(255,255,255,.45);
}
.xfce4-panel button:checked, .xfce4-panel button:active {
  background-image: linear-gradient(to bottom,
    rgba(255,255,255,.45) 0%, rgba(255,255,255,.15) 48%,
    rgba(0,40,90,.20) 52%, rgba(255,255,255,.25) 100%);
  border-color: rgba(255,255,255,.85);
  box-shadow: inset 0 1px 4px rgba(0,40,90,.55);
}
CSSEOF
ln -sf frutiger-panel-solid.css "$STAGE/.config/gtk-3.0/frutiger-panel.css"
cat > "$STAGE/.config/gtk-3.0/gtk.css" <<'CSSEOF'
/* Frutiger OS — a aparência da barra de tarefas fica em frutiger-panel.css */
@import url("frutiger-panel.css");
CSSEOF

# --- CSS glossy próprio (só no modo reserva, por cima do Greybird)
if [[ $USE_CSS_OVERLAY -eq 1 ]]; then
cat >> "$STAGE/.config/gtk-3.0/gtk.css" <<'EOF'
/* Frutiger Aero — overlay glossy */
button:not(.flat), headerbar button:not(.flat) {
  background-image: linear-gradient(to bottom, #ffffff 0%, #e8f7ff 48%, #bfe7fb 52%, #e4f7ff 100%);
  border: 1px solid #5f9fc4; border-radius: 4px; color: #12324a;
  box-shadow: inset 0 1px rgba(255,255,255,.95); text-shadow: 0 1px rgba(255,255,255,.7);
}
button:not(.flat):hover {
  background-image: linear-gradient(to bottom, #ffffff 0%, #f2fcff 48%, #8fe2ff 52%, #cdf6ff 100%);
  border-color: #2a9fd6;
}
button:not(.flat):active, button:not(.flat):checked {
  background-image: linear-gradient(to bottom, #9fd6ee, #d2f0ff);
}
headerbar, .titlebar, menubar {
  background-image: linear-gradient(to bottom, #a3ecff 0%, #4cc3ee 50%, #25a8de 52%, #6fd8f7 100%);
  color: #06324d; text-shadow: 0 1px rgba(255,255,255,.55);
}
menu, .menu, .popup { background-image: linear-gradient(to bottom, #ffffff, #eaf8ff); border: 1px solid #8cc3df; }
menuitem:hover, row:selected, *:selected {
  background-image: linear-gradient(to bottom, #6fd3fa, #1c9be0); color: #ffffff;
}
progressbar progress {
  background-image: linear-gradient(to bottom, #c4f79a, #56d02f 50%, #38b020 52%, #86e45e);
  border-radius: 3px; border: 1px solid #2c8d1a;
}
scale highlight { background-image: linear-gradient(to bottom, #8fe9ff, #1fa8e0); }
tooltip { background-image: linear-gradient(to bottom, #ffffff, #d9f3ff); color: #12324a; border: 1px solid #5f9fc4; }
EOF
fi

# --- script de 1º login: garante o wallpaper mesmo se o nome do monitor for outro
cat > /usr/local/bin/frutiger-firstlogin <<'EOF'
#!/bin/sh
WP="@WP@"
keys=""
for i in $(seq 1 20); do
  keys=$(xfconf-query -c xfce4-desktop -l 2>/dev/null | grep '/last-image$')
  [ -n "$keys" ] && break
  sleep 2
done
for k in $keys; do xfconf-query -c xfce4-desktop -p "$k" -s "$WP"; done
for k in $(xfconf-query -c xfce4-desktop -l 2>/dev/null | grep '/image-style$'); do
  xfconf-query -c xfce4-desktop -p "$k" -s 5
done
rm -f "$HOME/.config/autostart/frutiger-firstlogin.desktop"
exit 0
EOF
sed -i "s|@WP@|$WALLPAPER|" /usr/local/bin/frutiger-firstlogin
chmod 755 /usr/local/bin/frutiger-firstlogin
cat > "$STAGE/.config/autostart/frutiger-firstlogin.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Frutiger first login
Exec=/usr/local/bin/frutiger-firstlogin
OnlyShowIn=XFCE;
X-GNOME-Autostart-enabled=true
EOF

# --- deploy: /etc/skel (novos usuários) e usuário-alvo
log "Aplicando configurações"
cp -a "$STAGE"/. /etc/skel/
chown root:root /etc/skel && chmod 755 /etc/skel
if [[ -n $TARGET_USER && -d $TARGET_HOME ]]; then
  if [[ -d $TARGET_HOME/.config/xfce4 ]]; then
    cp -a "$TARGET_HOME/.config/xfce4" "$TARGET_HOME/.config/xfce4.bak-$(date +%s)"
  fi
  [[ -e $TARGET_HOME/.config/Thunar/uca.xml ]] && rm -f "$STAGE/.config/Thunar/uca.xml"
  [[ -L $TARGET_HOME/.config/gtk-3.0/frutiger-panel.css ]] && rm -f "$STAGE/.config/gtk-3.0/frutiger-panel.css"
  cp -a "$STAGE"/. "$TARGET_HOME"/
  # cp -a copiou também os atributos do diretório temporário (root, 700): restaura a home
  chown "$TARGET_USER:$(id -gn "$TARGET_USER")" "$TARGET_HOME"
  chmod 700 "$TARGET_HOME"
  chown -R "$TARGET_USER:$(id -gn "$TARGET_USER")" "$TARGET_HOME/.config"
  for g in audio video netdev plugdev cdrom; do
    getent group "$g" >/dev/null && usermod -aG "$g" "$TARGET_USER" || true
  done
fi

# ------------------------- 2d. LIGHTDM + WALLPAPER ---------------------------
log "Configurando LightDM"
mkdir -p /etc/lightdm/lightdm.conf.d
cat > /etc/lightdm/lightdm.conf.d/50-frutiger.conf <<'EOF'
[Seat:*]
greeter-session=lightdm-gtk-greeter
user-session=xfce
EOF
# Placas antigas (SiS) nao expoem /dev/dri: sem isso o LightDM nunca abre a tela grafica
cat > /etc/lightdm/lightdm.conf.d/60-sis.conf <<'EOS'
[LightDM]
logind-check-graphical=false
EOS
cat > /etc/lightdm/lightdm-gtk-greeter.conf <<EOF
[greeter]
background=$WALLPAPER
user-background=false
theme-name=$GTK_THEME
icon-theme-name=$ICON_THEME
font-name=Open Sans 11
clock-format=%H:%M  -  %d/%m/%Y
position=50%,center
indicators=~host;~spacer;~clock;~spacer;~session;~a11y;~power
EOF

# --------------------------- 3. PERFORMANCE ----------------------------------
log "ZRAM (zstd, 50% da RAM)"
apt_install zram-tools
cat > /etc/default/zramswap <<'EOF'
ALGO=zstd
PERCENT=50
PRIORITY=100
EOF
systemctl enable zramswap.service >/dev/null 2>&1 || true
systemctl restart zramswap.service >/dev/null 2>&1 || true
sleep 1
if ! swapon --show 2>/dev/null | grep -q zram; then
  warn "zram-tools não ativou o zram; criando serviço próprio de reserva."
  systemctl disable --now zramswap.service >/dev/null 2>&1 || true
  cat > /usr/local/sbin/frutiger-zram <<'EOF'
#!/bin/sh
modprobe zram num_devices=1 || exit 1
echo zstd > /sys/block/zram0/comp_algorithm 2>/dev/null || true
kb=$(awk '/MemTotal/ {print $2}' /proc/meminfo)
echo $(( kb * 1024 / 2 )) > /sys/block/zram0/disksize
mkswap /dev/zram0 >/dev/null
swapon -p 100 /dev/zram0
EOF
  chmod 755 /usr/local/sbin/frutiger-zram
  cat > /etc/systemd/system/frutiger-zram.service <<'EOF'
[Unit]
Description=ZRAM swap (zstd, 50% da RAM)
After=local-fs.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/sbin/frutiger-zram

[Install]
WantedBy=multi-user.target
EOF
  systemctl daemon-reload
  systemctl enable --now frutiger-zram.service || warn "Falha ao ativar o zram de reserva."
fi

log "Ajustes de memória (sysctl)"
cat > /etc/sysctl.d/99-frutiger.conf <<'EOF'
vm.swappiness=100
vm.vfs_cache_pressure=50
vm.page-cluster=0
EOF
sysctl --system >/dev/null || warn "sysctl --system retornou erro."

log "earlyoom"
apt_install earlyoom
cat > /etc/default/earlyoom <<'EOF'
EARLYOOM_ARGS="-r 3600 -m 5 -s 10 --avoid '(^|/)(Xorg|lightdm|xfce4-session|xfwm4|xfce4-panel)$' --prefer '(^|/)(chromium)$'"
EOF
systemctl enable earlyoom.service >/dev/null 2>&1 || true
systemctl restart earlyoom.service >/dev/null 2>&1 || warn "earlyoom não reiniciou agora (ok após reboot)."

log "CPU em modo performance"
apt_try cpufrequtils
cat > /etc/default/cpufrequtils <<'EOF'
ENABLE="true"
GOVERNOR="performance"
EOF
cat > /usr/local/sbin/frutiger-governor <<'EOF'
#!/bin/sh
modprobe acpi_cpufreq 2>/dev/null || true
for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
  [ -w "$f" ] && echo performance > "$f"
done
exit 0
EOF
chmod 755 /usr/local/sbin/frutiger-governor
cat > /etc/systemd/system/frutiger-governor.service <<'EOF'
[Unit]
Description=Trava o governador de CPU em performance
After=multi-user.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/sbin/frutiger-governor

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable cpufrequtils.service >/dev/null 2>&1 || true
systemctl enable --now frutiger-governor.service || warn "Não foi possível aplicar o governador agora."
if ! ls /sys/devices/system/cpu/cpu0/cpufreq >/dev/null 2>&1; then
  warn "Este kernel/BIOS não expõe cpufreq; o governador não terá efeito."
fi

log "Tampa do notebook: HandleLidSwitch=ignore"
LOGIND=/etc/systemd/logind.conf
[[ -f $LOGIND ]] || touch "$LOGIND"
grep -q '^\[Login\]' "$LOGIND" || printf '[Login]\n' >> "$LOGIND"
set_kv "$LOGIND" HandleLidSwitch ignore
set_kv "$LOGIND" HandleLidSwitchExternalPower ignore
set_kv "$LOGIND" HandleLidSwitchDocked ignore
systemctl kill -s HUP systemd-logind >/dev/null 2>&1 || true

# ------------------------ 4. NAVEGADOR, VÍDEO, TRABALHO ----------------------
log "Chromium + policies"
apt_install chromium
cat > /etc/chromium.d/frutiger-flags <<'EOF'
export CHROMIUM_FLAGS="$CHROMIUM_FLAGS --disable-gpu --disable-smooth-scrolling --disable-features=MediaRouter,Translate --no-default-browser-check --enable-low-end-device-mode"
EOF
mkdir -p /etc/chromium/policies/managed
cat > /etc/chromium/policies/managed/frutiger.json <<EOF
{
  "ExtensionInstallForcelist": [
    "$UBLOCK_ID;$CRX_UPDATE_URL",
    "$H264_ID;$CRX_UPDATE_URL"
  ],
  "HardwareAccelerationModeEnabled": false,
  "BackgroundModeEnabled": false,
  "DefaultBrowserSettingEnabled": false,
  "MetricsReportingEnabled": false
}
EOF
chmod 644 /etc/chromium/policies/managed/frutiger.json
update-alternatives --set x-www-browser /usr/bin/chromium >/dev/null 2>&1 || true
update-alternatives --set gnome-www-browser /usr/bin/chromium >/dev/null 2>&1 || true

log "mpv, LibreOffice, Atril, File Roller"
apt_install mpv
mkdir -p /etc/mpv
cat > /etc/mpv/mpv.conf <<'EOF'
profile=fast
vo=xv,x11
hwdec=no
framedrop=vo
cache=yes
demuxer-max-bytes=64MiB
EOF
apt_install libreoffice-writer libreoffice-calc libreoffice-gtk3 \
            libreoffice-style-colibre
apt_try libreoffice-l10n-pt-br
apt_try hunspell-pt-br
apt_install atril file-roller zip unzip unar
apt_try 7zip p7zip-full

cat > /etc/xdg/mimeapps.list <<'EOF'
[Default Applications]
x-scheme-handler/http=chromium.desktop
x-scheme-handler/https=chromium.desktop
text/html=chromium.desktop
application/pdf=atril.desktop
video/mp4=mpv.desktop
video/x-matroska=mpv.desktop
video/webm=mpv.desktop
video/x-msvideo=mpv.desktop
audio/mpeg=mpv.desktop
application/zip=org.gnome.FileRoller.desktop
application/x-rar=org.gnome.FileRoller.desktop
application/vnd.rar=org.gnome.FileRoller.desktop
application/x-7z-compressed=org.gnome.FileRoller.desktop
EOF

# ------------------------ 4b. FERRAMENTAS FRUTIGER (v2) ----------------------
log "Ferramentas Frutiger: papéis de parede, informações do sistema e loja"
apt_install python3 python3-gi gir1.2-gtk-3.0 gir1.2-gdkpixbuf-2.0 pciutils

cat > /usr/local/bin/frutiger-sysinfo <<'PYEOF'
#!/usr/bin/env python3
"""Informações do Sistema — Frutiger OS"""
import os
import platform
import shutil
import subprocess

import gi
gi.require_version("Gtk", "3.0")
from gi.repository import GLib, Gtk


def read(path, default=""):
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            return f.read()
    except OSError:
        return default


def os_name():
    for line in read("/etc/os-release").splitlines():
        if line.startswith("PRETTY_NAME="):
            return line.split("=", 1)[1].strip().strip('"')
    return platform.system()


def cpu_model():
    for line in read("/proc/cpuinfo").splitlines():
        if line.startswith("model name"):
            return " ".join(line.split(":", 1)[1].split())
    return platform.processor() or "desconhecido"


def gpu_name():
    try:
        out = subprocess.run(["lspci"], capture_output=True, text=True, timeout=5).stdout
    except Exception:
        return "desconhecida"
    names = []
    for line in out.splitlines():
        if any(k in line for k in ("VGA compatible", "3D controller", "Display controller")):
            names.append(line.split(": ", 1)[-1].strip())
    return "\n".join(names) or "desconhecida"


def meminfo():
    d = {}
    for line in read("/proc/meminfo").splitlines():
        k, _, v = line.partition(":")
        parts = v.split()
        if parts and parts[0].isdigit():
            d[k] = int(parts[0])  # kB
    return d


def cpu_times():
    line = read("/proc/stat").splitlines()[0].split()[1:]
    vals = [int(x) for x in line[:8]]
    return sum(vals), vals[3] + vals[4]  # total, idle(+iowait)


def temperature():
    temps = []
    hw = "/sys/class/hwmon"
    if os.path.isdir(hw):
        for h in os.listdir(hw):
            p = os.path.join(hw, h)
            for fn in os.listdir(p):
                if fn.startswith("temp") and fn.endswith("_input"):
                    v = read(os.path.join(p, fn)).strip()
                    if v.lstrip("-").isdigit():
                        temps.append(int(v) / 1000)
    tz = "/sys/class/thermal"
    if not temps and os.path.isdir(tz):
        for z in os.listdir(tz):
            if z.startswith("thermal_zone"):
                v = read(os.path.join(tz, z, "temp")).strip()
                if v.lstrip("-").isdigit():
                    temps.append(int(v) / 1000)
    temps = [t for t in temps if 0 < t < 120]
    return max(temps) if temps else None


def fmt_kb(kb):
    gib = kb / 1048576
    return f"{gib:.1f} GB" if gib >= 1 else f"{kb / 1024:.0f} MB"


def fmt_uptime(sec):
    sec = int(sec)
    d, r = divmod(sec, 86400)
    h, r = divmod(r, 3600)
    m = r // 60
    return (f"{d}d " if d else "") + f"{h}h {m}min"


class App(Gtk.Window):
    def __init__(self):
        super().__init__(title="Informações do Sistema")
        self.set_default_size(470, 560)
        self.set_border_width(14)
        self.set_icon_name("computer")
        self.connect("destroy", Gtk.main_quit)

        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        self.add(box)

        mem = meminfo()
        disk = shutil.disk_usage("/")
        static = [
            ("Sistema", os_name()),
            ("Kernel", platform.release()),
            ("Processador", f"{cpu_model()} ({os.cpu_count() or 1} threads)"),
            ("Placa de vídeo", gpu_name()),
            ("Memória", fmt_kb(mem.get("MemTotal", 0))),
            ("Disco (/)", f"{disk.used / 1e9:.0f} GB usados de {disk.total / 1e9:.0f} GB"),
        ]
        grid = Gtk.Grid(column_spacing=14, row_spacing=6)
        box.pack_start(grid, False, False, 0)
        for i, (name, value) in enumerate(static):
            lab = Gtk.Label(xalign=0, yalign=0)
            lab.set_markup(f"<b>{GLib.markup_escape_text(name)}</b>")
            val = Gtk.Label(label=value, xalign=0, wrap=True)
            val.set_hexpand(True)
            grid.attach(lab, 0, i, 1, 1)
            grid.attach(val, 1, i, 1, 1)
        self.uptime = Gtk.Label(xalign=0)
        up_lab = Gtk.Label(xalign=0)
        up_lab.set_markup("<b>Ligado há</b>")
        grid.attach(up_lab, 0, len(static), 1, 1)
        grid.attach(self.uptime, 1, len(static), 1, 1)

        box.pack_start(Gtk.Separator(), False, False, 4)
        self.bars = {}
        for key in ("CPU", "Memória RAM", "Swap / zram", "Temperatura"):
            lab = Gtk.Label(xalign=0)
            lab.set_markup(f"<b>{key}</b>")
            bar = Gtk.ProgressBar()
            bar.set_show_text(True)
            box.pack_start(lab, False, False, 0)
            box.pack_start(bar, False, False, 0)
            self.bars[key] = bar

        self.prev = cpu_times()
        self.tick()
        GLib.timeout_add_seconds(1, self.tick)

    def tick(self):
        total, idle = cpu_times()
        dt, di = total - self.prev[0], idle - self.prev[1]
        self.prev = (total, idle)
        pct = max(0.0, min(100.0, 100.0 * (dt - di) / dt)) if dt > 0 else 0.0
        self.bars["CPU"].set_fraction(pct / 100)
        self.bars["CPU"].set_text(f"{pct:.0f}%")

        m = meminfo()
        tot = m.get("MemTotal", 1)
        used = tot - m.get("MemAvailable", 0)
        self.bars["Memória RAM"].set_fraction(min(1.0, used / tot))
        self.bars["Memória RAM"].set_text(f"{fmt_kb(used)} / {fmt_kb(tot)}")

        st = m.get("SwapTotal", 0)
        if st:
            su = st - m.get("SwapFree", 0)
            self.bars["Swap / zram"].set_fraction(min(1.0, su / st))
            self.bars["Swap / zram"].set_text(f"{fmt_kb(su)} / {fmt_kb(st)}")
        else:
            self.bars["Swap / zram"].set_fraction(0)
            self.bars["Swap / zram"].set_text("sem swap")

        t = temperature()
        if t is None:
            self.bars["Temperatura"].set_fraction(0)
            self.bars["Temperatura"].set_text("indisponível")
        else:
            self.bars["Temperatura"].set_fraction(min(1.0, t / 100))
            self.bars["Temperatura"].set_text(f"{t:.0f} °C")

        try:
            self.uptime.set_text(fmt_uptime(float(read("/proc/uptime").split()[0])))
        except (ValueError, IndexError):
            self.uptime.set_text("—")
        return True


def main():
    win = App()
    win.show_all()
    Gtk.main()


if __name__ == "__main__":
    main()
PYEOF
chmod 755 /usr/local/bin/frutiger-sysinfo

cat > /usr/local/bin/frutiger-wallpaper <<'PYEOF'
#!/usr/bin/env python3
"""Papéis de parede — Frutiger OS"""
import glob
import os
import subprocess

import gi
gi.require_version("Gtk", "3.0")
gi.require_version("GdkPixbuf", "2.0")
from gi.repository import GdkPixbuf, Gtk

DIR = "/usr/share/backgrounds"
NOMES = {"aero": "Aqua (padrão)"}


def pretty(path):
    base = os.path.splitext(os.path.basename(path))[0]
    base = base[len("frutiger-"):] if base.startswith("frutiger-") else base
    return NOMES.get(base, base.replace("-", " ").capitalize())


def xq(*args):
    return subprocess.run(["xfconf-query", "-c", "xfce4-desktop", *args],
                          capture_output=True, text=True, timeout=10)


def apply_wallpaper(path):
    try:
        keys = [l for l in xq("-l").stdout.splitlines() if l.endswith("/last-image")]
    except Exception:
        return False
    if not keys:
        keys = ["/backdrop/screen0/monitor0/workspace0/last-image"]
    ok = True
    for k in keys:
        r = xq("-p", k, "-n", "-t", "string", "-s", path)
        ok = ok and r.returncode == 0
        style = k[: -len("last-image")] + "image-style"
        xq("-p", style, "-n", "-t", "int", "-s", "5")
    return ok


class App(Gtk.Window):
    def __init__(self):
        super().__init__(title="Papéis de parede")
        self.set_default_size(720, 520)
        self.set_icon_name("preferences-desktop-wallpaper")
        self.connect("destroy", Gtk.main_quit)

        vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        vbox.set_border_width(10)
        self.add(vbox)

        scroll = Gtk.ScrolledWindow()
        scroll.set_vexpand(True)
        vbox.pack_start(scroll, True, True, 0)
        self.flow = Gtk.FlowBox()
        self.flow.set_selection_mode(Gtk.SelectionMode.NONE)
        self.flow.set_valign(Gtk.Align.START)
        self.flow.set_homogeneous(True)
        self.flow.set_max_children_per_line(4)
        self.flow.set_min_children_per_line(2)
        self.flow.set_row_spacing(10)
        self.flow.set_column_spacing(10)
        scroll.add(self.flow)

        for path in sorted(glob.glob(os.path.join(DIR, "frutiger-*.png"))):
            self.add_item(path)

        bottom = Gtk.Box(spacing=8)
        vbox.pack_start(bottom, False, False, 0)
        self.status = Gtk.Label(label="Clique em uma imagem para aplicar.", xalign=0)
        bottom.pack_start(self.status, True, True, 0)
        btn = Gtk.Button(label="Escolher outro arquivo…")
        btn.connect("clicked", self.on_choose)
        bottom.pack_end(btn, False, False, 0)

    def add_item(self, path):
        try:
            pix = GdkPixbuf.Pixbuf.new_from_file_at_size(path, 200, 112)
        except Exception:
            return
        item = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        item.pack_start(Gtk.Image.new_from_pixbuf(pix), False, False, 0)
        item.pack_start(Gtk.Label(label=pretty(path)), False, False, 0)
        button = Gtk.Button()
        button.add(item)
        button.connect("clicked", lambda _b, p=path: self.apply(p))
        self.flow.add(button)

    def apply(self, path):
        if apply_wallpaper(path):
            self.status.set_text(f"Aplicado: {pretty(path)}")
        else:
            self.status.set_text("Não consegui aplicar (a área de trabalho está rodando?).")

    def on_choose(self, _btn):
        dlg = Gtk.FileChooserDialog(title="Escolher imagem", transient_for=self,
                                    action=Gtk.FileChooserAction.OPEN)
        dlg.add_buttons("Cancelar", Gtk.ResponseType.CANCEL, "Abrir", Gtk.ResponseType.OK)
        flt = Gtk.FileFilter()
        flt.set_name("Imagens")
        for pat in ("*.png", "*.jpg", "*.jpeg", "*.webp", "*.bmp"):
            flt.add_pattern(pat)
            flt.add_pattern(pat.upper())
        dlg.add_filter(flt)
        home_pics = os.path.expanduser("~/Imagens")
        if os.path.isdir(home_pics):
            dlg.set_current_folder(home_pics)
        if dlg.run() == Gtk.ResponseType.OK:
            self.apply(dlg.get_filename())
        dlg.destroy()


def main():
    win = App()
    win.show_all()
    Gtk.main()


if __name__ == "__main__":
    main()
PYEOF
chmod 755 /usr/local/bin/frutiger-wallpaper

cat > /usr/local/bin/frutiger-store <<'PYEOF'
#!/usr/bin/env python3
"""Loja Frutiger — instala e remove aplicativos (apt) de uma lista curada"""
import os
import re
import subprocess

import gi
gi.require_version("Gtk", "3.0")
from gi.repository import GLib, Gtk

# (pacote, nome, descrição) — opções leves para PCs antigos
CATALOGO = [
    ("Internet", [
        ("firefox-esr", "Firefox ESR", "Navegador alternativo"),
        ("thunderbird", "Thunderbird", "Programa de e-mail"),
        ("transmission-gtk", "Transmission", "Cliente de torrent leve"),
        ("filezilla", "FileZilla", "Cliente FTP"),
    ]),
    ("Multimídia", [
        ("vlc", "VLC", "Toca praticamente qualquer vídeo"),
        ("audacious", "Audacious", "Player de música leve"),
        ("audacity", "Audacity", "Editor de áudio"),
    ]),
    ("Gráficos", [
        ("gimp", "GIMP", "Editor de imagens"),
        ("inkscape", "Inkscape", "Desenho vetorial"),
        ("ristretto", "Ristretto", "Visualizador de imagens leve"),
        ("xfce4-screenshooter", "Capturas de tela", "Tira prints da tela"),
    ]),
    ("Escritório", [
        ("libreoffice-impress", "LibreOffice Impress", "Apresentações de slides"),
        ("mousepad", "Mousepad", "Editor de texto simples"),
        ("galculator", "Galculator", "Calculadora"),
    ]),
    ("Utilitários", [
        ("gparted", "GParted", "Gerencia partições de disco"),
        ("timeshift", "Timeshift", "Cópias de segurança do sistema"),
        ("xfce4-taskmanager", "Gerenciador de tarefas", "Mostra e encerra programas"),
        ("baobab", "Analisador de disco", "Mostra o que ocupa espaço"),
        ("bleachbit", "BleachBit", "Limpeza de arquivos temporários"),
        ("simple-scan", "Digitalizador", "Usa o scanner"),
    ]),
    ("Jogos", [
        ("gnome-mines", "Campo Minado", "Clássico"),
        ("gnome-sudoku", "Sudoku", "Quebra-cabeça de números"),
        ("aisleriot", "Paciência", "Coleção de jogos de cartas"),
    ]),
]

PKG_RE = re.compile(r"^[a-z0-9][a-z0-9+.\-]*$")
ENV_C = {**os.environ, "LC_ALL": "C"}


def instalado(pkg):
    r = subprocess.run(["dpkg-query", "-W", "-f=${db:Status-Abbrev}", pkg],
                       capture_output=True, text=True)
    return r.returncode == 0 and r.stdout.strip() == "ii"


def disponivel(pkg):
    r = subprocess.run(["apt-cache", "policy", pkg], capture_output=True, text=True, env=ENV_C)
    out = r.stdout
    return bool(out.strip()) and "Candidate: (none)" not in out


def rodar_no_terminal(comando_root):
    """Abre um terminal e roda o comando como root (sudo ou su, conforme o usuário)."""
    script = (
        'cmd="$1"\n'
        'if [ "$(id -u)" -eq 0 ]; then sh -c "$cmd"\n'
        'elif id -nG | grep -qw sudo; then sudo sh -c "$cmd"\n'
        'else echo "Digite a senha do root:"; su -c "$cmd"\n'
        'fi\n'
        'echo; echo "Concluído. Pressione Enter para fechar."; read _\n'
    )
    return subprocess.Popen(["xfce4-terminal", "--title", "Loja Frutiger",
                             "-x", "sh", "-c", script, "sh", comando_root])


class App(Gtk.Window):
    def __init__(self):
        super().__init__(title="Loja Frutiger")
        self.set_default_size(560, 560)
        self.set_icon_name("system-software-install")
        self.connect("destroy", Gtk.main_quit)
        self.proc = None
        self.linhas = []  # (pkg, status_label, botao)

        vbox = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        vbox.set_border_width(10)
        self.add(vbox)

        nb = Gtk.Notebook()
        nb.set_vexpand(True)
        vbox.pack_start(nb, True, True, 0)
        for categoria, apps in CATALOGO:
            lista = Gtk.ListBox(selection_mode=Gtk.SelectionMode.NONE)
            for pkg, nome, desc in apps:
                lista.add(self.linha(pkg, nome, desc))
            sc = Gtk.ScrolledWindow()
            sc.add(lista)
            nb.append_page(sc, Gtk.Label(label=categoria))

        busca = Gtk.Box(spacing=6)
        vbox.pack_start(busca, False, False, 0)
        self.entry = Gtk.Entry(placeholder_text="Instalar outro pacote pelo nome (ex.: htop)")
        self.entry.connect("activate", self.on_pacote_livre)
        busca.pack_start(self.entry, True, True, 0)
        b = Gtk.Button(label="Instalar")
        b.connect("clicked", self.on_pacote_livre)
        busca.pack_start(b, False, False, 0)

        rodape = Gtk.Box(spacing=8)
        vbox.pack_start(rodape, False, False, 0)
        self.status = Gtk.Label(label="", xalign=0)
        rodape.pack_start(self.status, True, True, 0)
        up = Gtk.Button(label="Atualizar lista de pacotes")
        up.connect("clicked", lambda _b: self.executar("apt-get update"))
        rodape.pack_end(up, False, False, 0)

        self.atualizar_estado()

    def linha(self, pkg, nome, desc):
        row = Gtk.Box(spacing=10)
        row.set_border_width(8)
        textos = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        n = Gtk.Label(xalign=0)
        n.set_markup(f"<b>{GLib.markup_escape_text(nome)}</b>")
        d = Gtk.Label(label=desc, xalign=0)
        textos.pack_start(n, False, False, 0)
        textos.pack_start(d, False, False, 0)
        row.pack_start(textos, True, True, 0)
        st = Gtk.Label(label="")
        row.pack_start(st, False, False, 0)
        btn = Gtk.Button(label="Instalar")
        btn.connect("clicked", lambda _b, p=pkg: self.alternar(p))
        row.pack_start(btn, False, False, 0)
        self.linhas.append((pkg, st, btn))
        return row

    def atualizar_estado(self):
        for pkg, st, btn in self.linhas:
            if instalado(pkg):
                st.set_text("Instalado")
                btn.set_label("Remover")
                btn.set_sensitive(True)
            elif disponivel(pkg):
                st.set_text("")
                btn.set_label("Instalar")
                btn.set_sensitive(True)
            else:
                st.set_text("")
                btn.set_label("Indisponível")
                btn.set_sensitive(False)

    def ocupado(self):
        if self.proc is not None and self.proc.poll() is None:
            self.status.set_text("Aguarde: já existe uma instalação em andamento.")
            return True
        return False

    def executar(self, comando_root):
        if self.ocupado():
            return
        self.status.set_text("Executando no terminal…")
        self.proc = rodar_no_terminal(comando_root)
        GLib.timeout_add_seconds(1, self.vigiar)

    def vigiar(self):
        if self.proc is not None and self.proc.poll() is None:
            return True
        self.status.set_text("Concluído.")
        self.atualizar_estado()
        return False

    def alternar(self, pkg):
        if not PKG_RE.match(pkg):
            return
        acao = "remove" if instalado(pkg) else "install"
        self.executar(f"apt-get {acao} -y {pkg}")

    def on_pacote_livre(self, _w):
        pkg = self.entry.get_text().strip()
        if not PKG_RE.match(pkg):
            self.status.set_text("Nome de pacote inválido (use letras minúsculas, números, + . -).")
            return
        self.executar(f"apt-get install -y {pkg}")
        self.entry.set_text("")


def main():
    win = App()
    win.show_all()
    Gtk.main()


if __name__ == "__main__":
    main()
PYEOF
chmod 755 /usr/local/bin/frutiger-store

cat > /usr/share/applications/frutiger-sysinfo.desktop <<'DEOF'
[Desktop Entry]
Type=Application
Name=Informações do Sistema
Comment=Mostra CPU, RAM, placa de vídeo e temperatura
Exec=/usr/local/bin/frutiger-sysinfo
Icon=computer
Terminal=false
Categories=System;Monitor;
DEOF
cat > /usr/share/applications/frutiger-wallpaper.desktop <<'DEOF'
[Desktop Entry]
Type=Application
Name=Papéis de parede
Comment=Troca o papel de parede da área de trabalho
Exec=/usr/local/bin/frutiger-wallpaper
Icon=preferences-desktop-wallpaper
Terminal=false
Categories=Settings;DesktopSettings;
DEOF
cat > /usr/share/applications/frutiger-store.desktop <<'DEOF'
[Desktop Entry]
Type=Application
Name=Loja Frutiger
Comment=Instalar e remover aplicativos
Exec=/usr/local/bin/frutiger-store
Icon=system-software-install
Terminal=false
Categories=System;PackageManager;
DEOF
chmod 644 /usr/share/applications/frutiger-*.desktop

# ------------------------ 4c. VISUAL AERO E OTIMIZAÇÕES (v3) -----------------
log "Botão Iniciar em esfera, gerenciador de tarefas e utilitários"
apt_try xfce4-taskmanager
apt_try libgtk-3-bin
apt_try libnotify-bin
mkdir -p /usr/share/icons/hicolor/scalable/apps
cat > /usr/share/icons/hicolor/scalable/apps/frutiger-start.svg <<'ORBEOF'
<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
<defs>
  <radialGradient id="body" cx="0.5" cy="0.85" r="0.95">
    <stop offset="0" stop-color="#8ff3ff"/>
    <stop offset="0.45" stop-color="#2a97e6"/>
    <stop offset="1" stop-color="#083a86"/>
  </radialGradient>
  <linearGradient id="rim" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#ffffff" stop-opacity=".95"/>
    <stop offset="1" stop-color="#9fe8ff" stop-opacity=".35"/>
  </linearGradient>
  <linearGradient id="gloss" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#ffffff" stop-opacity=".95"/>
    <stop offset="1" stop-color="#ffffff" stop-opacity=".05"/>
  </linearGradient>
  <linearGradient id="leaf" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#d9ff9a"/>
    <stop offset="1" stop-color="#2fb62a"/>
  </linearGradient>
</defs>
<circle cx="32" cy="32" r="30" fill="url(#body)" stroke="url(#rim)" stroke-width="2.4"/>
<path d="M32 46 C 20 42 17 28 24 19 C 31 22 40 22 45 14 C 49 27 44 41 32 46 Z" fill="url(#leaf)" stroke="#ffffff" stroke-opacity=".85" stroke-width="1.4"/>
<path d="M32 44 C 33 35 37 27 43 20" fill="none" stroke="#ffffff" stroke-opacity=".7" stroke-width="1.3" stroke-linecap="round"/>
<circle cx="19" cy="42" r="3.2" fill="#ffffff" fill-opacity=".35" stroke="#ffffff" stroke-opacity=".8" stroke-width="1"/>
<circle cx="14.5" cy="34" r="1.8" fill="#ffffff" fill-opacity=".3" stroke="#ffffff" stroke-opacity=".7" stroke-width=".8"/>
<ellipse cx="32" cy="17" rx="22" ry="12.5" fill="url(#gloss)"/>
</svg>
ORBEOF
chmod 644 /usr/share/icons/hicolor/scalable/apps/frutiger-start.svg
gtk-update-icon-cache -f /usr/share/icons/hicolor >/dev/null 2>&1 || true

# efeito de vidro (EXPERIMENTAL): liga o compositor do xfwm4 e deixa a barra translúcida
cat > /usr/local/bin/frutiger-glass <<'GEOF'
#!/usr/bin/env bash
# Uso: frutiger-glass on | off | toggle | status
CSS="$HOME/.config/gtk-3.0"
xq() { xfconf-query "$@"; }
is_on() { [[ "$(xq -c xfwm4 -p /general/use_compositing 2>/dev/null)" == true ]]; }
notify() { command -v notify-send >/dev/null 2>&1 && notify-send "Frutiger OS" "$1" || echo "$1"; }
glass_on() {
  xq -c xfwm4 -p /general/use_compositing -n -t bool -s true
  for k in show_frame_shadow show_popup_shadow show_dock_shadow; do
    xq -c xfwm4 -p "/general/$k" -n -t bool -s true
  done
  xq -c xfwm4 -p /general/frame_opacity -n -t int -s 92
  mkdir -p "$CSS"; ln -sf frutiger-panel-glass.css "$CSS/frutiger-panel.css"
  (xfce4-panel -r >/dev/null 2>&1 &)
  notify "Efeito vidro ligado. Se ficar lento, desligue em: frutiger-glass off"
}
glass_off() {
  xq -c xfwm4 -p /general/use_compositing -n -t bool -s false
  for k in show_frame_shadow show_popup_shadow show_dock_shadow; do
    xq -c xfwm4 -p "/general/$k" -n -t bool -s false
  done
  xq -c xfwm4 -p /general/frame_opacity -n -t int -s 100
  mkdir -p "$CSS"; ln -sf frutiger-panel-solid.css "$CSS/frutiger-panel.css"
  (xfce4-panel -r >/dev/null 2>&1 &)
  notify "Efeito vidro desligado."
}
case "${1:-status}" in
  on) glass_on ;;
  off) glass_off ;;
  toggle) if is_on; then glass_off; else glass_on; fi ;;
  status) if is_on; then echo "ligado"; else echo "desligado"; fi ;;
  *) echo "Uso: frutiger-glass on|off|toggle|status"; exit 1 ;;
esac
GEOF
chmod 755 /usr/local/bin/frutiger-glass
cat > /usr/share/applications/frutiger-glass.desktop <<'DEOF'
[Desktop Entry]
Type=Application
Name=Efeito vidro (liga/desliga)
Comment=Experimental: transparência estilo Aero. Pode deixar o PC mais lento.
Exec=/usr/local/bin/frutiger-glass toggle
Icon=preferences-desktop-theme
Terminal=false
Categories=Settings;DesktopSettings;
DEOF
chmod 644 /usr/share/applications/frutiger-glass.desktop

log "Otimizações extras do sistema"
cat > /etc/sysctl.d/98-frutiger-extra.conf <<'EOF'
vm.dirty_background_ratio=5
vm.dirty_ratio=15
kernel.nmi_watchdog=0
EOF
sysctl --system >/dev/null || warn "sysctl --system retornou erro."

mkdir -p /etc/systemd/journald.conf.d
cat > /etc/systemd/journald.conf.d/frutiger.conf <<'EOF'
[Journal]
SystemMaxUse=50M
RuntimeMaxUse=30M
Compress=yes
EOF
systemctl restart systemd-journald >/dev/null 2>&1 || true

# serviços que só atrasam o boot ou gastam CPU neste tipo de PC
for svc in ModemManager.service NetworkManager-wait-online.service man-db.timer e2scrub_all.timer; do
  systemctl disable --now "$svc" >/dev/null 2>&1 || true
done

# apt: sem pacotes "recomendados" e sem listas de traduções (atualiza bem mais rápido)
cat > /etc/apt/apt.conf.d/99frutiger <<'EOF'
APT::Install-Recommends "false";
APT::Install-Suggests "false";
Acquire::Languages "none";
EOF

# desliga a ponte de acessibilidade dos programas GTK (economiza RAM e CPU)
cat > /etc/X11/Xsession.d/56frutiger-env <<'EOF'
export NO_AT_BRIDGE=1
EOF
chmod 644 /etc/X11/Xsession.d/56frutiger-env

# disco rígido (HDD): escalonador BFQ deixa o sistema mais responsivo
cat > /etc/udev/rules.d/60-frutiger-ioscheduler.rules <<'EOF'
ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="1", ATTR{queue/scheduler}="bfq"
EOF
udevadm control --reload >/dev/null 2>&1 || true
udevadm trigger --subsystem-match=block --action=change >/dev/null 2>&1 || true

# noatime na raiz (menos escrita no disco); só mantém se o remount funcionar
if grep -Eq '^[^#[:space:]]+[[:space:]]+/[[:space:]]+ext4[[:space:]]' /etc/fstab \
   && ! grep -Eq '^[^#[:space:]]+[[:space:]]+/[[:space:]]+ext4[[:space:]]+[^[:space:]]*noatime' /etc/fstab; then
  cp -a /etc/fstab /etc/fstab.bak-frutiger
  sed -Ei 's|^([^#[:space:]]+[[:space:]]+/[[:space:]]+ext4[[:space:]]+)([^[:space:]]+)|\1noatime,\2|' /etc/fstab
  if mount -o remount / >/dev/null 2>&1; then
    log "noatime aplicado na raiz"
  else
    cp -a /etc/fstab.bak-frutiger /etc/fstab
    warn "Não consegui aplicar noatime; /etc/fstab restaurado."
  fi
fi

# ------------------------ 5. REDE, SERVIÇOS, FINALIZAÇÃO ---------------------
log "NetworkManager assumindo as interfaces"
mkdir -p /etc/NetworkManager
if [[ -f /etc/network/interfaces ]] && grep -Eq '^[[:space:]]*(iface|allow-hotplug|auto)[[:space:]]+(wl|en|eth)' /etc/network/interfaces; then
  cp -a /etc/network/interfaces "/etc/network/interfaces.bak-frutiger"
  sed -Ei '/^[[:space:]]*(auto|allow-hotplug|iface)[[:space:]]+(wl|en|eth)/s/^/#/' /etc/network/interfaces
  warn "Interfaces comentadas em /etc/network/interfaces (backup: interfaces.bak-frutiger)."
fi
systemctl enable NetworkManager.service >/dev/null 2>&1 || true

log "Ativando LightDM e boot gráfico"
echo /usr/sbin/lightdm > /etc/X11/default-display-manager
systemctl enable lightdm.service >/dev/null 2>&1 || true
systemctl set-default graphical.target >/dev/null 2>&1 || true

apt-get clean

cat <<EOF

=============================================================================
 Frutiger OS instalado com sucesso.
 Log:  $LOG
 Tema GTK: $GTK_THEME | Bordas xfwm4: $XFWM_THEME | Ícones: $ICON_THEME

 Reinicie para entrar no LightDM:   sudo reboot
=============================================================================
EOF
