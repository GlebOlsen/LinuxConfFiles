# Keyring

Login password on the tty unlocks the GNOME keyring (tty -> startx -> i3).
Needs `gnome-keyring`.

## 1. `/etc/pam.d/login`

```
#%PAM-1.0

auth       requisite    pam_nologin.so
auth       include      system-local-login
auth       optional     pam_gnome_keyring.so
account    include      system-local-login
session    optional     pam_gnome_keyring.so auto_start
session    include      system-local-login
password   include      system-local-login
```

The keyring `session` line must come before the `session include`, or the keyring
ends up on the wrong D-Bus and i3 cannot reach it.

## 2. i3 config

```
exec --no-startup-id gnome-keyring-daemon --start --components=secrets
```

## Check

```
busctl --user get-property org.freedesktop.secrets /org/freedesktop/secrets/collection/login org.freedesktop.Secret.Collection Locked
```

`b false` = working. Log out fully to test, and run `startx` within 2 minutes of login.
