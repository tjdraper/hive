# Security

## Reporting a vulnerability

Report it privately through [GitHub's vulnerability reporting](https://github.com/tjdraper/hive/security/advisories/new), not in a public issue. Include the version, what an attacker needs (network access, a paired device, an account on the Hive Mac) and what they gain.

Fixes go into the next release. Only the latest release is supported.

## The security model

Hive holds SSH keys and database passwords for your servers, and copies of everything on them, so it's built on the assumption that every network it's on, a VPN like Tailscale included, is the open internet.

**Connections.** Every connection to Hive is TLS 1.3. There's no plain HTTP mode. Hive's TLS key is in the Hive Mac's Secure Enclave and can't be copied off it. Beekeeper pins that key when it pairs and refuses any other, so a changed key means pairing again, never a warning to click through.

**Devices.** Each device that pairs makes its own key in its Secure Enclave and signs in by signing a fresh challenge with it. There are no passwords to guess or reuse. Without signing in, Hive answers only a health check, a sign-in challenge, and pairing while a pairing window is open. Failed sign-ins and pairing attempts are rate limited per address and per device. Any paired device can revoke any other.

**Pairing.** The first device is Beekeeper on the Hive Mac, which pairs over a local connection that Hive accepts only from a Beekeeper signed by the same developer team as Hive. Every other device pairs with a single-use code that expires after about five minutes, from a pairing window opened on a device that's already paired.

**Confirmation.** Actions that delete backups, send a secret somewhere new or give a new device access need Face ID, Touch ID or the device's password, even in an open session. Changing a server's host, port or user, or the email server's host, clears the password that went with it, so a stolen session can't point Hive at another machine and collect it.

**Secrets at rest.** Each secret is encrypted with a key in the Hive Mac's Secure Enclave. A copy of Hive's data folder can't be opened on any other Mac. Secrets can be written through Beekeeper but never read back, and they never appear in a log.

**The daemon.** Hive runs as a LaunchDaemon so it starts at boot, then gives up root for good and runs as the user who installed it. It refuses to start from a `Hive.app` that anyone but root can change.

**SSH.** Hive makes a separate SSH key for each server. It connects only after you've confirmed the server's host key, and never to a server whose host key has changed until you confirm the new one. Keys reach `ssh` through an agent Hive starts for each connection, never a file. Database passwords never appear on a command line, on the Mac or the server.

**Recovery.** Recovery files hold every secret, encrypted to a recovery key that Hive never has: Beekeeper makes it, shows it once for your password manager, and gives Hive only the public half.

**What it doesn't protect.** Snapshots on the backup drive aren't encrypted. They hold your servers' files and database dumps, so anyone with the drive, or with your account on the Hive Mac, can read them. Keep the drive somewhere only you can reach.

## Scout

Scout sends each server's metrics to Hive. It's built so that someone who takes over the Hive can't use it to reach into your servers, and someone who takes over a server can't use it to reach the Hive.

**Scout only sends.** It never listens on a port, and never runs, reads, or changes anything because Hive asked over its connection. Hive's answers carry only acknowledgements and refusals. Everything it reads is fixed in Scout itself, never chosen by Hive. Installing and updating go over SSH instead, below.

**It runs unprivileged,** as a `hive-scout` system user, under a systemd unit that locks down the rest of the system: no capabilities, no new privileges, a read-only system, and only its own state folder writable. On a Mac, only root can read other users' processes, so launchd starts Scout as root, but that process only takes samples and hands each one down a pipe to a second process running as `_hive-scout`. Root reads nothing back from it, nothing from the network, and nothing in the state folder.

**Connecting.** Scout connects over TLS 1.3 on Hive's own port and pins Hive's key, as Beekeeper does, and refuses any other. After a restore or Regenerate Identity, every Scout has to enroll again. A Scout signs in with a challenge, as a device does, and its session reaches only Scout's routes, for its own server. A device's session can't use them either.

**Its key.** Each Scout makes its own P-256 key when it enrolls, kept in a file only `hive-scout` can read, in `/var/lib/hive-scout` (`/Library/Application Support/Hive Scout/` on a Mac). Servers have no Secure Enclave, so root on the server can read it. With it, they can send false figures for that server and nothing else. Hive limits how often a Scout sends, how much, how many names it introduces, and which values it accepts, so a server that's been taken over can fill only its own share of the metrics database. Nothing a Scout sends goes into a command Hive runs. Removing a server's metrics, or the server, revokes its key at once.

**Enrolling.** Adding metrics to a server gives it access to the Hive, so it needs Face ID, Touch ID, or the password, like pairing. The enrollment code is single-use and expires after 15 minutes. Scout reads it from standard input, so it never shows in `ps`, `sudo`'s log, or the journal. Scout enrolls through the pairing endpoint, so Hive answers nothing new without signing in.

**The pasted command.** Beekeeper builds the command you paste as root itself, from the download address and SHA-256s built into Beekeeper, not from anything Hive sends. It checks the enrollment code and the SSH user's name against strict patterns first, so a Hive taken over by someone else can't slip a command of its own into it. The command downloads the binary into a temporary folder, and stops unless its SHA-256 matches. Nothing is piped from the internet into a shell.

**Updates.** Scout never updates itself. Hive updates it over SSH, through `hive-scout manage`, which checks every update before installing it: a statement of its version, CPU type, and SHA-256, signed with the key that signs the apps' Sparkle updates, for a binary held in memory, and newer than the one installed. It stages the binary where only root can write and renames it into place. So whoever controls the Hive can install only genuine, current Scout releases. Hive itself installs only a Scout that `Hive.app` carries, checked against its signed statement.

**The `sudo` rule.** Where Hive's SSH user has no root access, installing with `--ssh-user` lets that user run exactly `/usr/local/bin/hive-scout manage` as root without a password, with no other arguments, through `sudo`, or `doas` on servers without it. The name is checked before it's written, and the rule with `visudo -c` or `doas -C` before it's kept. `manage` reads one request: report Scout's status, update it to a newer signed release, enroll it again with a new code, give it the Hive's addresses, or uninstall it. So someone who took over the Hive could, through the rule, uninstall Scout, or enroll it with a Hive of their own so its figures go there instead. New addresses alone can't do that, since Scout still refuses any key but the one it pinned. They can't run anything else as root, or install anything but a genuine, newer Scout.

Where Hive already signs in as root or has passwordless `sudo`, it installs Scout with that access, which it had anyway.
