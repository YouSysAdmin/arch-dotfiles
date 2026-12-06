---
title: "Fingerprint and FIDO2"
description: "A finger or a security key for sudo, polkit, the lock screen and the disk."
weight: 40
---

## Fingerprint

```sh
dotfiles fingerprint          # set up
dotfiles fingerprint off      # take it out again
```

It installs fprintd, checks there's a reader it supports, enrolls a finger and adds it to sudo and
polkit. The lock screen takes it on its own (Settings → Lock screen → Fingerprint unlock turns that
off).

MacBooks: Touch ID doesn't work on Arch (T2 Macs have it only on Ubuntu/Debian, through macOS's
enrolled fingers).

## Security key (FIDO2)

```sh
dotfiles fido2                # register a key (run again to add a spare)
dotfiles fido2 off
```

It registers the key in `/etc/fido2/fido2`, owned by root, and puts it first for sudo and polkit:
touch the key when it blinks. Without the key plugged in, the password is asked as before. A key
with a PIN asks for it when registering only, and sudo then takes a touch.

It also offers the lock screen: press Enter on the empty field, then touch the key (the password
still works).

## Unlocking the disk with the key

```sh
dotfiles disk-fido2
dotfiles disk-fido2 off       # remove the key slots and the option
```

This enrolls the key in the disk's encryption (with the key's PIN unless you choose a touch only),
adds it to the default boot entry and rebuilds the initramfs. At boot: the PIN and a touch with the
key in, the password without it. Boot waits a second for the key, so plug it in before turning on.
Run it again for a spare key. The fallback boot entry asks for the password only.

TPM2 unlocking and a paper recovery key: [Disk encryption](/security/disk-encryption/#unlocking-with-tpm2-or-fido2).
