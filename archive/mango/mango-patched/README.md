# Patched mango

mango 0.19.18 with two patches (`mango-0.19.18.patch`):

- Overview cards carry no copy of the wallpaper.
- `focus_gradient=` draws the focused border as a gradient.

## Files

| Path | Role |
| :--- | :--- |
| `~/.local/bin/mango` | Launcher: patched build if its version matches the rpm, else `/usr/bin/mango`. |
| `~/.local/libexec/mango-patched` | Patched binary. |
| `build.sh` | Rebuilds it in a podman container; scenefx is bundled at a pinned commit. |

## Gradient

```ini
focus_gradient=0xff0000ff,0xffff00ff,0x00ff00ff,0x0000ffff,0Xff00ffff,90
```

2 to 5 colours, then the angle (CSS convention, 90 = left to right). In the
overview the focused border stays solid `focus_color`.

## After a mango update

The launcher falls back to the packaged mango: an "Unknown keyword:
focus_gradient" bar shows at login.

1. Run `~/.local/share/mango-patched/build.sh`.
2. If there is no patch for the new version: copy the old patch to
   `mango-<version>.patch`, rerun, fix any hunk that fails.
3. Log out and start `mango`.

## Keys

| Key | Action |
| :--- | :--- |
| Mod+F | full width toggle |
| Mod+Shift+F | fake fullscreen |
| Mod+Ctrl+F | real fullscreen |
| Mod+C | centre the column |
| Mod+R / plus / minus | width: cycle / wider / narrower (`~/.local/bin/mango-width`) |
| Mod+Shift+plus / minus | height in a stacked column |
| Mod+Z | zoom (`cargo install --git https://github.com/nolight132/wayzoomy`) |
| Mod+Alt+C | colour picker |

## Undo

Delete `~/.local/bin/mango` and the `focus_gradient=` line.

## Testing

Never start a second mango directly (it stops the live session's
`graphical-session.target` on exit). Run it headless in a sandbox:

```sh
mkdir -p /tmp/mango-test && cd /tmp/mango-test
rg -v '^(exec_once|monitor_rule)' ~/.config/mango/config.conf > t.conf
bwrap --ro-bind / / --dev-bind /dev /dev --proc /proc --tmpfs /run/user/1000 --tmpfs /tmp \
  --bind /tmp/mango-test /tmp/mango-test --unshare-pid --unshare-ipc --unshare-net --die-with-parent \
  --unsetenv WAYLAND_DISPLAY --unsetenv DISPLAY --unsetenv DBUS_SESSION_BUS_ADDRESS \
  --unsetenv MANGO_INSTANCE_SIGNATURE --unsetenv NOTIFY_SOCKET \
  --setenv WLR_BACKENDS headless --setenv WLR_LIBINPUT_NO_DEVICES 1 \
  --setenv WLR_RENDER_DRM_DEVICE /dev/dri/renderD128 \
  ~/.local/libexec/mango-patched -c /tmp/mango-test/t.conf -s /tmp/mango-test/probe.sh
```

`probe.sh` runs inside it: `foot &`, `mmsg dispatch ...`, `grim`, then
`mmsg dispatch quit`.
