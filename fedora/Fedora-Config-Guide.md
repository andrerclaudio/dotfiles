# Fedora initial configuration guide

> Target: Fedora 44 and later (dnf5, GNOME 50+, Wayland-only session).
>
> Each script writes a log to `~/fedora-setup-<stage>.log`. Check it for
> packages DNF could not find.

```text
  Fresh Fedora install
          │
          ▼
  ┌────────────────────────────────────┐
  │ core.sh     repos, upgrade, swap,  │──▶ tools/change_swap.sh
  │             git, wallpapers        │──▶ tools/colors_gruv.py
  └────────────────────────────────────┘
          │ reboot
          ▼
  ┌────────────────────────────────────┐
  │ apps.sh     DNF, Flatpak           │
  └────────────────────────────────────┘
          │ reboot
          ▼
  ┌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┐
  ╎ by hand:    Nvidia driver, reboot  ╎
  ╎             Oh My Zsh, reboot      ╎
  ╎             sign-ins               ╎
  └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
          │
          ▼
  ┌────────────────────────────────────┐
  │ extra.sh    tools, configs         │
  └────────────────────────────────────┘
          │ reboot
          ▼
  ┌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┐
  ╎ by hand:    Atuin                  ╎
  ╎             Snap apps              ╎
  └╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┘
          │
          ▼
  ┌────────────────────────────────────┐
  │ desktop.sh  extensions, shortcuts, │──▶ tools/gnome_app_grid.sh
  │             grid                   │──▶ tools/spotify_launch.py
  └────────────────────────────────────┘
          │ reboot
          ▼
  Phases 2-3, by hand
```

## Phase 1: Automated scripts and shell setup

> The stage scripts are already executable; no `chmod` needed.

1. Run the Core script and restart:

    ```shell
    cd ~/dotfiles/fedora   # wherever you cloned the repo
    ./core.sh
    sudo reboot
    ```

    *The reboot applies your new `dialout` group membership.*

    *The script also creates an 8 GiB swap file at `/swapfile`, used once zram
    is full.*

    *It runs `tools/colors_gruv.py`, which writes a 1920x1080 PNG of each muted
    Gruvbox color to `~/.local/share/backgrounds`, where Settings lists them.*

2. Run the Apps script and restart:

    ```shell
    cd ~/dotfiles/fedora
    ./apps.sh
    sudo reboot
    ```

    *Installs apps from DNF and Flathub, then starts Syncthing.*

    *The Flatpak stage installs one app at a time, printing `[n/total] <app-id>`.*

    *From now on, use the Alacritty or Ghostty terminal.*

3. Install the Nvidia drivers (if needed) and restart:

    ```shell
    sudo dnf install -y akmod-nvidia xorg-x11-drv-nvidia-cuda
    ```

    *Wait for the kernel module to finish building before rebooting, or you
    boot to a black screen. It's done when this prints a version:*

    ```shell
    modinfo -F version nvidia
    ```

    *With Secure Boot on, the module won't load until you sign it or turn
    Secure Boot off.*

    ```shell
    sudo reboot
    ```

    *Do this before `extra.sh`, or the Ollama install fails.*

4. Install Oh My Zsh and restart:

    ```shell
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
    ```

    *If it leaves you in a new Zsh prompt, type `exit` before you restart:*

    ```shell
    sudo reboot
    ```

5. Sign in to your accounts:
    - Open Google Chrome and sign in.
    - Go to GitHub and sign in.
    - Open VS Code and start Sync.

6. Run the Extra script and restart:

    ```shell
    cd ~/dotfiles/fedora
    ./extra.sh
    sudo reboot
    ```

    *Only its first step uses sudo.*

    *It replaces `~/.zshrc`, keeping the old one as `~/.zshrc.bak`.*

    *The Ollama models are the slow step.*

    *The first `distrobox enter` of each container takes a few minutes.*

7. Install Atuin:

    ```shell
    curl --proto '=https' --tlsv1.2 -LsSf https://setup.atuin.sh | sh
    ```

    *Its setup asks what to capture and where to sync, then signs you in.*

    *Untick Threads if you don't want your AI agent sessions recorded.*

    *Then compare `~/.atuin/config.toml` with the repo's `atuin/config.toml`.*

    *Copy the repo's `atuin/themes/gruvbox.toml` into `~/.atuin/themes`.*

8. Install the Snap apps:

    ```shell
    sudo snap install spotify
    sudo snap install pycharm --classic
    ```

9. Run the Desktop script and restart. Use a terminal inside the GNOME
   session, not SSH or a TTY:

    ```shell
    cd ~/dotfiles/fedora
    ./desktop.sh
    sudo reboot
    ```

    *The extensions it installs start after the reboot, with default settings.*

    *It also replaces your app folders and dash.*

## Phase 2: Network settings

1. Change the DNS addresses:

    Go to Wi-Fi settings, change DNS from automatic to manual, and add:
    - IPv4: `8.8.8.8, 8.8.4.4`
    - IPv6: `2001:4860:4860::8888, 2001:4860:4860::8844`

## Phase 3: Checks and extras

1. Check the inotify limit (VS Code):

    `core.sh` already writes `/etc/sysctl.d/99-inotify.conf` and applies it.
    Confirm it stuck:

    ```shell
    sysctl fs.inotify.max_user_watches
    ```

    *Should print `524288`. If not, run `sudo sysctl --system`.*

2. Install your preferred PWAs.

    *To list the Gmail PWA under Default Apps > Mail, run this, and again if
    Gmail drops out of that list:*

    ```shell
    cd ~/dotfiles/fedora
    ../tools/gmail_pwa_mailto.sh
    ```

3. Install any other GNOME extensions you want, on top of the ones
   `desktop.sh` installs.

4. Initialize the tmux plugins:

    Open a tmux session and press `prefix + I` (default prefix: `Ctrl+b`) to
    install the plugins listed in `tmux.conf`.

    *Needs the TPM clone that `extra.sh` installs.*
