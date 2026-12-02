#!/bin/bash

# ============================================================
# ARCH / CACHYOS + NIRI + ZSH DOTFILES INSTALLER
# ============================================================

set -e

sudo -v

# Detect if the script is being run locally or via curl/wget
if [ -d "$HOME/.local/share/my-dotfiles" ]; then
    DOTFILES_DIR="$HOME/.local/share/my-dotfiles"
elif [ -d "$HOME/my-dotfiles" ]; then
    DOTFILES_DIR="$HOME/my-dotfiles"
else
    # If run via curl, we need to clone the repo first!
    echo "--> Running via curl/wget. Cloning dotfiles repository first..."
    DOTFILES_DIR="$HOME/.local/share/my-dotfiles"
    if [ ! -d "$DOTFILES_DIR" ]; then
        sudo pacman -Sy --noconfirm --needed git
        git clone https://github.com/marioisnotavailable/my-dotfiles.git "$DOTFILES_DIR"
    fi
fi

echo "========================================"
echo " Starting Niri + Zsh Installation"
echo " Dotfiles located at: $DOTFILES_DIR"
echo "========================================"
echo

# 1. Install YAY (AUR Helper)
install_yay() {
    if ! command -v yay &>/dev/null; then
        echo "--> Installing yay..."
        # On CachyOS, yay is directly available in the cachyos repo
        if pacman -Si yay &>/dev/null; then
            sudo pacman -S --noconfirm --needed yay
        else
            sudo pacman -S --noconfirm --needed git base-devel
            rm -rf /tmp/yay
            git clone https://aur.archlinux.org/yay.git /tmp/yay
            cd /tmp/yay
            makepkg -si --noconfirm
            cd ~
            rm -rf /tmp/yay
        fi
    else
        echo "--> yay is already installed."
    fi
}

# 2. Install Packages (split into official repos + AUR for reliability)
install_packages() {
    echo "--> Installing official repository packages..."
    local repo_pkgs=(
        # Hardware & Core System Utilities
        zram-generator smartmontools hdparm ufw nss-mdns exfatprogs dosfstools

        # Base & Development
        base-devel git docker docker-compose npm python-pip python-setuptools pyenv jdk17-openjdk jre8-openjdk clang cmake ninja

        # Shell & Command Line Alternatives
        zsh zsh-autosuggestions zsh-syntax-highlighting starship zoxide fzf eza bat fd ripgrep jq pv yazi trash-cli unzip 7zip unrar wget curl ncdu tree btop htop fastfetch gum mediainfo rsync openssh nmap neomutt

        # Terminal Emulators
        wezterm ghostty

        # Web Browsers
        chromium firefox

        # File Managers
        nautilus

        # Editors & IDEs
        neovim lazygit opencode

        # Window Manager, Wayland Base & Theming
        niri greetd xwayland-satellite fuzzel ironbar swaybg dunst swayosd polkit-gnome gnome-keyring xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-gnome xdg-desktop-portal-wlr xdg-utils satty qt5ct qt6ct qt6-wayland matugen awww wayvnc

        # Media & Screen (Screenshot, Images, Video)
        grim slurp wl-clipboard cliphist wtype imv mpv vlc yt-dlp ffmpeg imagemagick loupe gpu-screen-recorder handbrake-cli tesseract tesseract-data-eng

        # Audio & Volume Controls
        pipewire wireplumber pipewire-pulse pipewire-alsa pipewire-jack gst-plugin-pipewire pavucontrol pamixer wiremix playerctl libpulse

        # Network & Bluetooth
        network-manager-applet networkmanager bluez bluez-utils blueman bluetui iwd sshfs proton-vpn-gtk-app

        # System & File Utilities
        gvfs gvfs-dnssd gvfs-smb udiskie pacman-contrib brightnessctl power-profiles-daemon plocate cups hplip system-config-printer sbctl

        # Fonts & Themes
        noto-fonts noto-fonts-emoji ttf-cascadia-mono-nerd ttf-jetbrains-mono-nerd gnome-themes-extra otf-font-awesome

        # Gaming
        steam gamescope

        # Applications
        discord libreoffice-fresh keepassxc obsidian ollama kdeconnect kicad wireshark-qt krita blender qbittorrent filezilla beets picard strawberry impala input-leap flatpak
    )

    sudo pacman -S --noconfirm --needed "${repo_pkgs[@]}"

    echo "--> Installing AUR packages..."
    local aur_pkgs=(
        # Hardware / Input
        xpadneo-dkms opentabletdriver

        # Development & IDEs
        python312 python-pynput visual-studio-code-insiders-bin clion datagrip clion-jre datagrip-jre github-desktop-bin claude-code
        android-platform android-sdk android-sdk-build-tools android-sdk-cmdline-tools-latest android-sdk-platform-tools

        # Wayland / Launcher / Theming
        wlogout sunsetr tinte walker xar bibata-cursor-theme yaru-icon-theme nautilus-open-any-terminal
        elephant elephant-calc elephant-clipboard elephant-desktopapplications elephant-files elephant-menus elephant-providerlist elephant-symbols elephant-todo

        # Gaming & Launchers
        heroic-games-launcher-bin modrinth-app-bin pandora-launcher-bin r2modman-bin balatro-mod-manager-bin

        # Applications
        spotify onlyoffice-bin localsend-bin aniworld-cli scilab-bin teams-for-linux-bin bambustudio-bin high-tide winboat-bin
        vmware-workstation vmware-keymaps
    )

    # Try batch install first; if any single AUR package fails, install the rest individually
    if ! yay -S --noconfirm --needed "${aur_pkgs[@]}"; then
        echo "--> Batch AUR install had an error. Retrying packages individually..."
        local failed_pkgs=()
        for pkg in "${aur_pkgs[@]}"; do
            yay -S --noconfirm --needed "$pkg" || failed_pkgs+=("$pkg")
        done
        if [ ${#failed_pkgs[@]} -gt 0 ]; then
            echo "--> WARNING: The following AUR packages failed to install: ${failed_pkgs[*]}"
        fi
    fi

    echo "--> Installing Flatpaks..."
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo || true
    flatpak install -y flathub com.usebottles.bottles org.vinegarhq.Sober || true
}

# 3. Configure Nvidia (If Present - CachyOS LTS & Arch compatible)
setup_nvidia() {
    if lspci -k | grep -A 2 -E "(VGA|3D)" | grep -iq nvidia; then
        echo "--> Nvidia GPU detected! Installing drivers and configuring Wayland..."
        local kernel_rel
        kernel_rel="$(uname -r)"

        # Pick the right kernel-matched Nvidia driver (CachyOS LTS, CachyOS, Arch LTS, or Arch)
        local nvidia_driver="nvidia-open-dkms"
        if [[ "$kernel_rel" == *cachyos-lts* ]] && pacman -Si linux-cachyos-lts-nvidia-open &>/dev/null; then
            nvidia_driver="linux-cachyos-lts-nvidia-open"
        elif [[ "$kernel_rel" == *cachyos* ]] && pacman -Si linux-cachyos-nvidia-open &>/dev/null; then
            nvidia_driver="linux-cachyos-nvidia-open"
        elif [[ "$kernel_rel" == *-lts* ]] && pacman -Si nvidia-open-lts &>/dev/null; then
            nvidia_driver="nvidia-open-lts"
        elif pacman -Si nvidia-open &>/dev/null; then
            nvidia_driver="nvidia-open"
        fi

        echo "--> Kernel '$kernel_rel' detected, using driver package: $nvidia_driver"
        sudo pacman -S --noconfirm --needed "$nvidia_driver" nvidia-utils nvidia-settings egl-wayland libva-nvidia-driver

        # Configure modprobe and mkinitcpio (early KMS)
        echo "--> Configuring kernel modules (Early KMS for Nvidia)..."
        echo "options nvidia_drm modeset=1 fbdev=1" | sudo tee /etc/modprobe.d/nvidia.conf > /dev/null

        if [ -f /etc/mkinitcpio.conf ]; then
            if ! grep -q "nvidia_drm" /etc/mkinitcpio.conf; then
                sudo sed -i 's/^MODULES=()/MODULES=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)/' /etc/mkinitcpio.conf
                sudo sed -i 's/^MODULES=""/MODULES="nvidia nvidia_modeset nvidia_uvm nvidia_drm"/' /etc/mkinitcpio.conf
            fi
            if ! grep -q "nvidia_drm" /etc/mkinitcpio.conf; then
                sudo sed -i 's/^MODULES=(\(.*\))/MODULES=(nvidia nvidia_modeset nvidia_uvm nvidia_drm \1)/' /etc/mkinitcpio.conf
            fi

            if command -v mkinitcpio &>/dev/null; then
                echo "--> Rebuilding initramfs..."
                sudo mkinitcpio -P
            fi
        fi

        echo "--> Nvidia configuration applied."
    else
        echo "--> No Nvidia GPU detected. Skipping Nvidia specific config."
    fi
}

# 4. Link Dotfiles
link_dotfiles() {
    echo "--> Linking dotfiles to ~/.config and ~/"

    mkdir -p "$HOME/.config"

    # Link everything in config/ to ~/.config/
    for config_dir in "$DOTFILES_DIR/config"/*; do
        if [ -d "$config_dir" ] || [ -f "$config_dir" ]; then
            target="$HOME/.config/$(basename "$config_dir")"
            if [ -e "$target" ] || [ -L "$target" ]; then
                echo "Backing up existing $target to $target.bak"
                rm -rf "$target.bak" 2>/dev/null || true
                mv "$target" "$target.bak"
            fi
            ln -s "$config_dir" "$target"
            echo "Linked $target -> $config_dir"
        fi
    done

    # Link everything in home/ to ~/
    for home_file in "$DOTFILES_DIR/home"/.*; do
        if [[ "$(basename "$home_file")" == "." || "$(basename "$home_file")" == ".." ]]; then
            continue
        fi

        if [ -f "$home_file" ]; then
            target="$HOME/$(basename "$home_file")"
            if [ -e "$target" ] || [ -L "$target" ]; then
                echo "Backing up existing $target to $target.bak"
                rm -rf "$target.bak" 2>/dev/null || true
                mv "$target" "$target.bak"
            fi
            ln -s "$home_file" "$target"
            echo "Linked $target -> $home_file"
        fi
    done

    # Link individual files inside home/.local/ (not the whole dir, as ~/.local may have other data)
    while IFS= read -r -d '' src; do
        rel="${src#$DOTFILES_DIR/home/}"
        target="$HOME/$rel"
        mkdir -p "$(dirname "$target")"
        if [ -e "$target" ] || [ -L "$target" ]; then
            echo "Backing up existing $target to $target.bak"
            rm -rf "$target.bak" 2>/dev/null || true
            mv "$target" "$target.bak"
        fi
        ln -s "$src" "$target"
        echo "Linked $target -> $src"
    done < <(find "$DOTFILES_DIR/home/.local" -type f -print0 2>/dev/null)

    # Ensure scripts have execute permissions
    chmod +x "$DOTFILES_DIR/home/.local/bin"/* "$DOTFILES_DIR/config/ironbar/scripts"/* 2>/dev/null || true
}

# 5. Setup Oh My Zsh & Change Default Shell
change_shell() {
    if [ ! -d "$HOME/.oh-my-zsh" ]; then
        echo "--> Installing Oh My Zsh..."
        git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"
    else
        echo "--> Oh My Zsh is already installed."
    fi

    echo "--> Changing shell to Zsh..."
    if [ "$SHELL" != "$(which zsh)" ]; then
        if [ -t 0 ]; then
            chsh -s "$(which zsh)" && echo "Shell changed to Zsh"
        else
            echo "(non-interactive) Skipping chsh – run 'chsh -s $(which zsh)' manually if desired"
        fi
    else
        echo "Zsh is already the default shell"
    fi
}

# 6. Configure Git
setup_git() {
    echo "--> Checking Git configuration..."
    if [ -t 0 ]; then
        if ! git config --global user.name >/dev/null 2>&1; then
            read -p "Enter your Git name (e.g., John Doe): " git_name
            git config --global user.name "$git_name"
        fi
        if ! git config --global user.email >/dev/null 2>&1; then
            read -p "Enter your Git email (e.g., john@example.com): " git_email
            git config --global user.email "$git_email"
        fi
    else
        if ! git config --global user.name >/dev/null 2>&1; then
            git config --global user.name "Mirko"
        fi
        if ! git config --global user.email >/dev/null 2>&1; then
            git config --global user.email "mirko@example.com"
        fi
    fi
    echo "--> Git is configured as: $(git config --global user.name) <$(git config --global user.email)>"
}

main() {
    echo "--> Configuring Pacman Tweaks & Multilib..."
    sudo sed -i 's/^#Color/Color/' /etc/pacman.conf
    sudo grep -q "^ILoveCandy" /etc/pacman.conf || sudo sed -i '/^Color/a ILoveCandy' /etc/pacman.conf
    sudo sed -i 's/^#ParallelDownloads/ParallelDownloads/' /etc/pacman.conf

    # Enable multilib for Steam and 32-bit gaming
    if grep -q "^#\[multilib\]" /etc/pacman.conf; then
        echo "Enabling [multilib] repository for Steam..."
        sudo sed -i '/^#\[multilib\]/{
N
s/^#\[multilib\]\n#Include/\[multilib\]\nInclude/
}' /etc/pacman.conf
        sudo pacman -Sy --noconfirm
    fi

    install_yay
    install_packages
    setup_nvidia
    link_dotfiles
    change_shell
    setup_git

    echo "--> Configuring PlatformIO UDEV Rules..."
    curl -fsSL https://raw.githubusercontent.com/platformio/platformio-core/develop/platformio/assets/system/99-platformio-udev.rules | sudo tee /etc/udev/rules.d/99-platformio-udev.rules > /dev/null
    sudo udevadm control --reload-rules || true
    sudo udevadm trigger || true

    echo "--> Enabling User and Systemd Services..."
    systemctl --user unmask xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-gnome xdg-desktop-portal-wlr 2>/dev/null || true
    systemctl --user enable --now xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-gnome xdg-desktop-portal-wlr 2>/dev/null || true

    systemctl --user daemon-reload || true
    systemctl --user enable --now walker.service swayosd.service elephant.service 2>/dev/null || true
    sudo systemctl enable --now cups.service NetworkManager.service bluetooth.service || true

    echo "--> Configuring Auto-login for user '$USER' in greetd..."
    local target_user="${SUDO_USER:-$USER}"
    sudo mkdir -p /etc/greetd
    if [ -f /etc/greetd/cosmic-greeter.toml ]; then
        sudo sed -i '/\[initial_session\]/,/^$/d' /etc/greetd/cosmic-greeter.toml 2>/dev/null || true
        sudo sed -i "1i [initial_session]\ncommand = \"niri-session\"\nuser = \"$target_user\"\n" /etc/greetd/cosmic-greeter.toml
    fi
    if [ -f /etc/greetd/config.toml ]; then
        sudo sed -i '/\[initial_session\]/,/^$/d' /etc/greetd/config.toml 2>/dev/null || true
        sudo sed -i "1i [initial_session]\ncommand = \"niri-session\"\nuser = \"$target_user\"\n" /etc/greetd/config.toml
    else
        sudo tee /etc/greetd/config.toml > /dev/null <<EOF
[terminal]
vt = 1

[initial_session]
command = "niri-session"
user = "$target_user"

[default_session]
command = "agreety --cmd niri-session"
user = "greeter"
EOF
    fi
    # Enable greetd if no other display manager is enabled
    if ! systemctl is-enabled display-manager.service &>/dev/null; then
        sudo systemctl enable greetd.service || true
    fi

    echo
    echo "========================================"
    echo " Installation Complete!"
    echo " -> Reboot your system or log out."
    echo " -> Select 'Niri' from your display manager to start."
    echo "========================================"
}

main "$@"
