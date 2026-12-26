# linuxconffiles

My linux "stuff" and configs.

## Layout

| Path | Contents |
|------|----------|
| `arch/` | Arch (i3/X11) dotfiles, laid out like `$HOME`: `arch/.config/i3/config` belongs at `~/.config/i3/config` |
| `fedora/` | Fedora (kolonne, Wayland) dotfiles, laid out like `$HOME` |
| `nixos/` | NixOS flake, not in use (parked for a future project) |
| `archive/` | Old setups and retired configs (Hyprland, Sway, niri, i3bar/i3status, ironbar, sfwbar, qutebrowser, Helium, vscode, zed, Doom Emacs, Focus, Helix, micro, older Neovim configs, yazi, ncspot) |

In `arch/`, `.local/bin/` holds the Lenovo helper scripts (fan, battery, screen).
`arch/KEYRING.md` documents the keyring setup (PAM, i3), including the
`/etc/pam.d/login` edit that lives outside `$HOME`.

## Stack

- i3 on X11, polybar, rio, rofi, bash, tmux.
- On Fedora: kolonne (own Wayland compositor) with can_opener (command `canopnr`) as launcher and clipboard menu.
- Editor: plugin-free Neovim (`arch/.config/nvim/init.lua`) with fzf, ripgrep, lazygit, scooter and gree.
- Music: spotatui (pane layout in `arch/.config/spotatui/pane_layout.yml`). Clock, timer and stopwatch: sigye.

## Credits

- Cursor theme: [Bibata_Cursor_Rainbow](https://github.com/ful1e5/Bibata_Cursor_Rainbow)
- Font: [Cartograph CF](https://github.com/g5becks/Cartograph)
