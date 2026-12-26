#!/bin/bash
# Fedora post-install, stage 3 of 4: tools and configs.

# No -e: one failed step should not abort the run.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"

# shellcheck source=SCRIPTDIR/lib.sh
source "$SCRIPT_DIR/lib.sh"

# No sudo in this stage, so no init_stage and its password prompt.
require_non_root
start_logging "$HOME/fedora-setup-extra.log"
trap stage_cleanup EXIT

banner "Installing extra tools and configs"

# Non-zero on failure, so callers can skip what depends on the clone.
clone() {
    if [[ -d "$2/.git" ]]; then
        echo "     already cloned: $2"
        return 0
    fi
    git clone --depth 1 "$1" "$2"
}

# Later steps call binaries the earlier ones drop in these dirs.
PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"

# 1. Nerd font
echo "---> Installing JetBrainsMono Nerd Font..."
# fc-cache registers the font without a re-login.
FONT_DIR="$HOME/.local/share/fonts/JetBrainsMono"
FONT_TAR=$(mktemp -t JetBrainsMono.XXXXXX.tar.xz)
mkdir -p "$FONT_DIR"
if curl --proto '=https' --tlsv1.2 -fsSL -o "$FONT_TAR" \
    https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz \
    && tar -xf "$FONT_TAR" -C "$FONT_DIR"; then
    fc-cache -f "$FONT_DIR"
    echo "     installed to $FONT_DIR"
else
    echo "!!! Font install failed."
fi
rm -f "$FONT_TAR"

# 2. Rust and Cargo utilities
echo "---> Installing Rust and Cargo utilities..."
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y

if [[ -f "$HOME/.cargo/env" ]]; then
    # shellcheck source=/dev/null
    source "$HOME/.cargo/env"
    cargo install tock dysk pueue leaf-markdown-viewer cargo-update \
        || echo "!!! cargo install failed."
else
    echo "!!! rustup failed; skipping the cargo installs."
fi

# 3. Eza Gruvbox theme
echo "---> Configuring the Eza Gruvbox theme..."
# Link only on a good clone, so theme.yml never dangles.
mkdir -p ~/.config/eza
if clone https://github.com/eza-community/eza-themes.git ~/.config/eza/eza-themes; then
    ln -sfn ~/.config/eza/eza-themes/themes/gruvbox-dark.yml ~/.config/eza/theme.yml
else
    echo "!!! Eza themes clone failed; skipping the theme link."
fi

# 4. Gruvbox Plus icon pack
echo "---> Installing the Gruvbox icons..."
# The clone stays in ~/.local/share; only its link goes in ~/.icons.
ICON_SRC="$HOME/.local/share/gruvbox-plus-icon-pack"
mkdir -p ~/.icons
if clone https://github.com/SylEleuth/gruvbox-plus-icon-pack.git "$ICON_SRC"; then
    ln -sfn "$ICON_SRC/Gruvbox-Plus-Dark" ~/.icons/Gruvbox-Plus-Dark
else
    echo "!!! Gruvbox icons clone failed; skipping the icon link."
fi

# 5. Zed
echo "---> Installing Zed..."
curl --proto '=https' --tlsv1.2 -fsSL https://zed.dev/install.sh | sh \
    || echo "!!! Zed install failed."

# 6. Herdr
echo "---> Installing Herdr..."
curl --proto '=https' --tlsv1.2 -fsSL https://herdr.dev/install.sh | sh \
    || echo "!!! Herdr install failed."

# 7. Antigravity CLI
echo "---> Installing Antigravity CLI..."
curl --proto '=https' --tlsv1.2 -fsSL https://antigravity.google/cli/install.sh | bash \
    || echo "!!! Antigravity CLI install failed."

# 8. Claude Code CLI
echo "---> Installing Claude Code CLI..."
curl --proto '=https' --tlsv1.2 -fsSL https://claude.ai/install.sh | bash \
    || echo "!!! Claude Code CLI install failed."

# 9. cliamp
echo "---> Installing cliamp..."
# Installs into ~/.local/bin, without root.
curl --proto '=https' --tlsv1.2 -fsSL https://cliamp.stream/install.sh | sh \
    || echo "!!! cliamp install failed."

# 10. Configs
echo "---> Copying configs into ~/.config..."
# config/ mirrors ~/.config.
mkdir -p "$HOME/.config"
cp -r "$REPO_ROOT/config/." "$HOME/.config/"

# 11. Pueue daemon
echo "---> Enabling the Pueue daemon..."
# Needs pueued (step 2) and its unit (step 10).
if have pueued; then
    systemctl --user daemon-reload
    systemctl --user enable --now pueued.service \
        || echo "!!! Pueue daemon failed to start."
else
    echo "!!! SKIPPED: pueued is not installed (step 2)."
fi

# 12. Zsh config
echo "---> Installing ~/.zshrc..."
# Replaces ~/.zshrc, keeping a differing one as ~/.zshrc.bak.
if [[ -f "$HOME/.zshrc" ]] && ! cmp -s "$REPO_ROOT/.zshrc" "$HOME/.zshrc"; then
    cp -f "$HOME/.zshrc" "$HOME/.zshrc.bak"
    echo "     previous ~/.zshrc saved as ~/.zshrc.bak"
fi
cp -f "$REPO_ROOT/.zshrc" "$HOME/.zshrc"
echo "     installed $HOME/.zshrc"

# 13. TPM (Tmux Plugin Manager)
echo "---> Installing the Tmux Plugin Manager..."
# Path tmux.conf uses; 'prefix + I' installs plugins.
clone https://github.com/tmux-plugins/tpm "$HOME/.config/tmux/plugins/tpm" \
    || echo "!!! TPM clone failed."

# 14. Yazi flavor
echo "---> Installing the Yazi Gruvbox flavor..."
# Needs step 10's theme.toml, which picks this flavor.
if have ya; then
    ya pkg add bennyyip/gruvbox-dark \
        || echo "!!! Yazi flavor install failed."
else
    echo "!!! SKIPPED: yazi is not installed."
fi

# 15. Distrobox containers
echo "---> Creating the Debian and Ubuntu containers..."
# Each container gets its own home folder.
DISTROBOX_HOMES="$HOME/Documents/Distrobox"
if have distrobox; then
    DB_PKGS="systemd libpam-systemd pipewire-audio-client-libraries git tmux"
    create_box() {  # $1 name, $2 image
        mkdir -p "$DISTROBOX_HOMES/$1"
        distrobox create --yes --name "$1" --hostname "$1" --init --image "$2" \
            --additional-packages "$DB_PKGS" --home "$DISTROBOX_HOMES/$1" \
            && echo "     enter it with 'distrobox enter $1'" \
            || echo "!!! failed: $1"
    }
    create_box Debian debian:latest
    create_box Ubuntu ubuntu:26.04
else
    echo "!!! SKIPPED: distrobox is not installed."
fi

banner "Extra tools and configs installed. Reboot, then continue the guide."
