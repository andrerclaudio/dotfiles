#!/bin/bash
# Fedora post-install, stage 3 of 4: tools and configs.

# No -e: one failed step should not abort the run.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"

# shellcheck source=SCRIPTDIR/lib.sh
source "$SCRIPT_DIR/lib.sh"

# Only step 1 gets sudo.
init_stage "$HOME/fedora-setup-extra.log"

banner "Installing extra tools and configs"

# Non-zero on failure, so callers can skip what depends on the clone.
clone() {
    if [[ -d "$2/.git" ]]; then
        echo "     already cloned: $2"
        return 0
    fi
    git clone --depth 1 "$1" "$2"
}

# 1. Ollama
echo "---> Installing Ollama..."
# Needs sudo; Nvidia machines need the driver first.
curl --proto '=https' --tlsv1.2 -fsSL https://ollama.com/install.sh | sh \
    || echo "!!! Ollama install failed."

echo "---> Dropping sudo for the remaining steps..."
drop_sudo

# Later steps call binaries the earlier ones drop in these dirs.
PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"

# 2. Nerd font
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

# 3. Rust and Cargo utilities
echo "---> Installing Rust and Cargo utilities..."
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y

if [[ -f "$HOME/.cargo/env" ]]; then
    # shellcheck source=/dev/null
    source "$HOME/.cargo/env"
    # --locked builds against the Cargo.lock each author published.
    cargo install --locked tock dysk pueue leaf-markdown-viewer cargo-update \
        || echo "!!! cargo install failed."
else
    echo "!!! rustup failed; skipping the cargo installs."
fi

# 4. Eza Gruvbox theme
echo "---> Configuring the Eza Gruvbox theme..."
# Link only on a good clone, so theme.yml never dangles.
mkdir -p ~/.config/eza
if clone https://github.com/eza-community/eza-themes.git ~/.config/eza/eza-themes; then
    ln -sfn ~/.config/eza/eza-themes/themes/gruvbox-dark.yml ~/.config/eza/theme.yml
else
    echo "!!! Eza themes clone failed; skipping the theme link."
fi

# 5. Gruvbox Plus icon pack
echo "---> Installing the Gruvbox icons..."
# The clone stays in ~/.local/share; only its link goes in ~/.icons.
ICON_SRC="$HOME/.local/share/gruvbox-plus-icon-pack"
mkdir -p ~/.icons
if clone https://github.com/SylEleuth/gruvbox-plus-icon-pack.git "$ICON_SRC"; then
    ln -sfn "$ICON_SRC/Gruvbox-Plus-Dark" ~/.icons/Gruvbox-Plus-Dark
else
    echo "!!! Gruvbox icons clone failed; skipping the icon link."
fi

# 6. Zed
echo "---> Installing Zed..."
curl --proto '=https' --tlsv1.2 -fsSL https://zed.dev/install.sh | sh \
    || echo "!!! Zed install failed."

# 7. Herdr
echo "---> Installing Herdr..."
curl --proto '=https' --tlsv1.2 -fsSL https://herdr.dev/install.sh | sh \
    || echo "!!! Herdr install failed."

# 8. Antigravity CLI
echo "---> Installing Antigravity CLI..."
curl --proto '=https' --tlsv1.2 -fsSL https://antigravity.google/cli/install.sh | bash \
    || echo "!!! Antigravity CLI install failed."

# 9. Claude Code CLI
echo "---> Installing Claude Code CLI..."
curl --proto '=https' --tlsv1.2 -fsSL https://claude.ai/install.sh | bash \
    || echo "!!! Claude Code CLI install failed."

# 10. cliamp
echo "---> Installing cliamp..."
# Installs into ~/.local/bin, without root.
curl --proto '=https' --tlsv1.2 -fsSL https://cliamp.stream/install.sh | sh \
    || echo "!!! cliamp install failed."

# 11. Configs
echo "---> Copying configs into ~/.config..."
# config/ mirrors ~/.config.
if [[ -d "$REPO_ROOT/config" ]]; then
    mkdir -p "$HOME/.config"
    cp -r "$REPO_ROOT/config/." "$HOME/.config/"
else
    echo "!!! SKIPPED: no config/ directory found at the repo root."
fi

# 12. Pueue daemon
echo "---> Enabling the Pueue daemon..."
# Needs pueued (step 3) and its unit (step 11).
if have pueued; then
    systemctl --user daemon-reload
    systemctl --user enable --now pueued.service \
        || echo "!!! Pueue daemon failed to start."
else
    echo "!!! SKIPPED: pueued is not installed (step 3)."
fi

# 13. Zsh config
echo "---> Installing ~/.zshrc..."
# Replaces ~/.zshrc, keeping a differing one as ~/.zshrc.bak.
if [[ -f "$REPO_ROOT/.zshrc" ]]; then
    if [[ -f "$HOME/.zshrc" ]] && ! cmp -s "$REPO_ROOT/.zshrc" "$HOME/.zshrc"; then
        cp -f "$HOME/.zshrc" "$HOME/.zshrc.bak"
        echo "     previous ~/.zshrc saved as ~/.zshrc.bak"
    fi
    cp -f "$REPO_ROOT/.zshrc" "$HOME/.zshrc"
    echo "     installed $HOME/.zshrc"
else
    echo "!!! SKIPPED: no .zshrc found at the repo root."
fi

# 14. TPM (Tmux Plugin Manager)
echo "---> Installing the Tmux Plugin Manager..."
# The path tmux.conf runs TPM from; plugins install with 'prefix + I'.
clone https://github.com/tmux-plugins/tpm "$HOME/.config/tmux/plugins/tpm" \
    || echo "!!! TPM clone failed."

# 15. Yazi flavor
echo "---> Installing the Yazi Gruvbox flavor..."
# Needs step 11's theme.toml, which picks this flavor.
if have ya; then
    ya pkg add bennyyip/gruvbox-dark \
        || echo "!!! Yazi flavor install failed."
else
    echo "!!! SKIPPED: yazi is not installed."
fi

# 16. Ollama models
echo "---> Pulling Ollama models..."
# Each pull is reported on its own; its progress goes to the terminal only.
if have ollama; then
    for model in deepseek-r1:1.5b gemma3:1b qwen3-vl:4b; do
        ollama pull "$model" >&3 2>&4 || echo "!!! failed: $model"
    done
else
    echo "!!! SKIPPED: ollama is not installed (step 1)."
fi

# 17. Distrobox containers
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
