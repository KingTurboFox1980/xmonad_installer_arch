#!/usr/bin/env bash
set -euo pipefail

if [ "$EUID" -eq 0 ]; then
    echo "Do not run this script as root. Run it as your normal user (sudo is used when needed)."
    exit 1
fi

# --- Optional: GitHub Dotfiles Repo ---
DOTFILES_REPO=""
DOTFILES_DIR="$HOME/dotfiles"

# --- Display Manager choice ("sddm" or "lightdm") ---
DISPLAY_MANAGER="sddm"

# --- Package groups (official repos) ---
WM_BAR_PKG=(
    xorg-server
    xorg-xinit
    xmonad
    xmonad-contrib
    xmobar
    polybar
    sxhkd
    picom
    conky
    rofi
    dmenu
    "$DISPLAY_MANAGER"
)

X11_DISPLAY_PKG=(
    xorg-xrandr
    xorg-xsetroot
    xorg-xev
    xorg-xmodmap
    xwallpaper
    xdotool
    xclip
    arandr
    redshift
)

FONTS_PKG=(
    ttf-cascadia-code-nerd
    noto-fonts-emoji
)

AUDIO_MEDIA_PKG=(
    pamixer
    pavucontrol
    playerctl
    volumeicon
    libcanberra
    cava
    yt-dlp
)

DESKTOP_UTILS_PKG=(
    kitty
    zsh
    dunst
    libnotify
    flameshot
    copyq
    blueman
    xfce4-power-manager
    polkit-gnome
    gnome-keyring
    libsecret
    yad
    evtest
    solaar
)

FILES_DISKS_PKG=(
    thunar
    thunar-archive-plugin
    thunar-volman
    gvfs
    file-roller
    gnome-disk-utility
    rclone
    fuse3
    acl
)

VIRT_PKG=(
    virt-manager
    qemu-desktop
    dnsmasq
    edk2-ovmf
)

CLI_SYSTEM_PKG=(
    imagemagick
    fzf
    ripgrep
    fd
    fastfetch
    starship
    neovim
    btrfs-progs
    snapper
    snap-pac
    grub-btrfs
)

DEV_BASE_PKG=(
    base-devel
    git
)

# --- Package groups (AUR) ---
AUR_PKG=(
    polychromatic
    openrazer-daemon
    openrazer-driver-dkms
    python-openrazer
    razer-cli
    python-pywal16
    python-pywalfox
    nwg-look
)

# --- Config directories & executable scripts ---
CONFIG_DIRS=(
    "$HOME/.config/xmonad/scripts"
    "$HOME/.config/xmobar"
    "$HOME/.config/polybar"
    "$HOME/.config/sxhkd"
    "$HOME/.config/picom"
    "$HOME/.config/dunst"
    "$HOME/.config/cava"
    "$HOME/.config/scripts"
    "$HOME/Pictures/Wallpapers"
)

SCRIPTS_TO_CHMOD=(
    "$HOME/.config/xmonad/scripts/setup-monitors.sh"
    "$HOME/.config/xmonad/scripts/autostart.sh"
    "$HOME/.config/xmonad/scripts/toggle_conky.sh"
    "$HOME/.config/xmonad/scripts/conky.sh"
    "$HOME/.config/xmonad/scripts/load_bar.sh"
    "$HOME/.config/xmonad/scripts/picom-toggle.sh"
    "$HOME/.config/xmonad/scripts/onedrive.sh"
    "$HOME/.config/polybar/launch.sh"
    "$HOME/.config/scripts/virt_manager_watch.sh"
    "$HOME/.config/scripts/wallpaper.sh"
    "$HOME/.config/scripts/razer_cycle.sh"
    "$HOME/.config/scripts/glow_rofi.sh"
    "$HOME/.config/scripts/show_dunst.sh"
    "$HOME/.config/scripts/onedrive.sh"
    "$HOME/.config/scripts/volume.sh"
)

echo "=== 1. Updating system & installing official packages ==="
sudo pacman -Syu --needed \
    "${DEV_BASE_PKG[@]}" \
    "${WM_BAR_PKG[@]}" \
    "${X11_DISPLAY_PKG[@]}" \
    "${FONTS_PKG[@]}" \
    "${AUDIO_MEDIA_PKG[@]}" \
    "${DESKTOP_UTILS_PKG[@]}" \
    "${FILES_DISKS_PKG[@]}" \
    "${VIRT_PKG[@]}" \
    "${CLI_SYSTEM_PKG[@]}"

if ! command -v paru >/dev/null 2>&1; then
    echo "=== paru not found; bootstrapping from AUR ==="
    PARU_TMP="$(mktemp -d)"
    git clone https://aur.archlinux.org/paru.git "$PARU_TMP/paru"
    (cd "$PARU_TMP/paru" && makepkg -si --needed --noconfirm)
    rm -rf "$PARU_TMP"
fi

echo "=== 2. Installing AUR packages with paru ==="
if command -v paru >/dev/null 2>&1; then
    paru -S --needed --noconfirm "${AUR_PKG[@]}"
else
    echo "paru installation failed. Install these manually from the AUR if needed:"
    printf '  - %s\n' paru "${AUR_PKG[@]}"
fi

echo "=== 3. Enabling sudo password asterisks (pwfeedback) ==="
if ! sudo test -f /etc/sudoers.d/pwfeedback; then
    echo 'Defaults pwfeedback' | sudo tee /etc/sudoers.d/pwfeedback >/dev/null
    sudo chmod 0440 /etc/sudoers.d/pwfeedback
    sudo visudo -c
else
    echo "pwfeedback already configured."
fi

echo "=== 4. Pulling dotfiles from GitHub (if configured) ==="
mkdir -p "${CONFIG_DIRS[@]}"
if [ -n "$DOTFILES_REPO" ]; then
    if [ -d "$DOTFILES_DIR/.git" ]; then
        git -C "$DOTFILES_DIR" pull --ff-only || true
    else
        git clone "$DOTFILES_REPO" "$DOTFILES_DIR"
    fi
    if [ -d "$DOTFILES_DIR/.config" ]; then
        cp -rn "$DOTFILES_DIR/.config/." "$HOME/.config/"
    fi
    [ -f "$DOTFILES_DIR/.zshrc" ] && cp -n "$DOTFILES_DIR/.zshrc" "$HOME/.zshrc"
    echo "Dotfiles copied from $DOTFILES_DIR (existing files preserved)."
else
    echo "DOTFILES_REPO is empty; skipping GitHub pull."
fi

echo "=== 5. Setting executable permissions on scripts ==="
for script in "${SCRIPTS_TO_CHMOD[@]}"; do
    if [ -f "$script" ]; then
        chmod +x "$script"
    fi
done

echo "=== 6. Full KVM / libvirt setup ==="
if getent group libvirt >/dev/null 2>&1; then
    sudo usermod -aG libvirt "$USER"
fi
sudo systemctl enable --now \
    virtqemud.socket \
    virtstoraged.socket \
    virtnetworkd.socket \
    virtnodedevd.socket \
    virtnwfilterd.socket \
    virtsecretd.socket \
    virtinterfaced.socket

echo "=== 7. OpenRazer auto-setup ==="
if getent group plugdev >/dev/null 2>&1; then
    sudo usermod -aG plugdev "$USER"
fi
if systemctl --user list-unit-files 2>/dev/null | grep -q '^openrazer-daemon\.service'; then
    systemctl --user enable --now openrazer-daemon.service || true
fi

echo "=== 8. Display Manager, wrapper & XMonad session entry ==="
sudo tee /usr/local/bin/xmonad-session >/dev/null <<'EOF'
#!/usr/bin/env bash
set -u
export XDG_SESSION_TYPE=x11
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"

if [ -x "$HOME/.config/xmonad/scripts/setup-monitors.sh" ]; then
    "$HOME/.config/xmonad/scripts/setup-monitors.sh" || true
fi

if [ -x "$HOME/.config/xmonad/scripts/autostart.sh" ]; then
    "$HOME/.config/xmonad/scripts/autostart.sh" &
fi

if [ -x "$HOME/.cache/xmonad/xmonad-x86_64-linux" ]; then
    exec "$HOME/.cache/xmonad/xmonad-x86_64-linux"
else
    exec /usr/bin/xmonad
fi
EOF
sudo chmod +x /usr/local/bin/xmonad-session

sudo mkdir -p /usr/share/xsessions
cat <<'EOF' | sudo tee /usr/share/xsessions/xmonad.desktop >/dev/null
[Desktop Entry]
Encoding=UTF-8
Name=XMonad
Comment=Lightweight X11 tiling window manager
Exec=/usr/local/bin/xmonad-session
Type=Application
EOF

CURRENT_DM="$(readlink -f /etc/systemd/system/display-manager.service 2>/dev/null || true)"
if [ -n "$CURRENT_DM" ]; then
    echo "Display manager already configured: $CURRENT_DM (skipping enable)"
else
    sudo systemctl enable --force "$DISPLAY_MANAGER" || true
fi

echo "=== 9. Default shell (zsh) & Pywal bootstrap ==="
ZSH_PATH="$(command -v zsh || true)"
if [ -n "$ZSH_PATH" ] && [ "${SHELL:-}" != "$ZSH_PATH" ]; then
    chsh -s "$ZSH_PATH" || true
fi

if [ ! -f "$HOME/.cache/wal/colors.sh" ] && command -v wal >/dev/null 2>&1; then
    FIRST_WALL="$(find "$HOME/Pictures/Wallpapers" -type f \( -iname '*.jpg' -o -iname '*.png' -o -iname '*.jpeg' \) | head -n1 || true)"
    if [ -n "$FIRST_WALL" ]; then
        wal -q -i "$FIRST_WALL" -n || true
    else
        wal -q --theme base16-dracula -n || true
    fi
fi

# Guard against Kitty remote-control errors during non-interactive bootstrap
if [ -n "${KITTY_LISTEN_ON:-}" ] && kitty @ ls >/dev/null 2>&1; then
    [ -f "$HOME/.cache/wal/colors-kitty.conf" ] && kitty @ set-colors --all "$HOME/.cache/wal/colors-kitty.conf" || true
fi

echo "=== 10. Recompiling XMonad (if xmonad.hs is present) ==="
if [ -f "$HOME/.xmonad/xmonad.hs" ] || [ -f "$HOME/.config/xmonad/xmonad.hs" ]; then
    # Move legacy in-config binary aside if it is not executable so XMonad builds cleanly
    if [ -f "$HOME/.config/xmonad/xmonad-x86_64-linux" ] && [ ! -x "$HOME/.config/xmonad/xmonad-x86_64-linux" ]; then
        mv "$HOME/.config/xmonad/xmonad-x86_64-linux" "$HOME/.config/xmonad/xmonad-x86_64-linux.bak"
    fi
    xmonad --recompile || true
fi

echo "=== Done! Log out and reboot so new group memberships (libvirt, plugdev) and zsh take effect. ==="
