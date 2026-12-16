---
title: "Security"
description: "Disk encryption, the firewall, DNS over HTTPS, fingerprint and FIDO2 keys."
weight: 40
icon: shield
---

What's on from the start:

- **Disk encryption:** `/` is LUKS2, unlocked at boot with the disk password. See
  [Disk encryption](/security/disk-encryption/) for the header backup, TPM2, FIDO2 and Secure Boot.
- **Firewall** for incoming connections: nothing gets in that you didn't ask for. See
  [Firewall](/security/firewall/).

One switch or command away:

- [DNS over HTTPS](/security/dns-over-https/): every DNS lookup encrypted.
- [Fingerprint and FIDO2](/security/fingerprint-and-fido2/): for sudo, polkit, the lock screen and
  the disk.
- [Autologin](/security/disk-encryption/#autologin): Settings → System. On by default with an
  encrypted disk.
- **Passwordless sudo:** Settings → System. On asks for the password once (polkit), off doesn't.

How these work inside: [Development → Security internals](/development/security/).
