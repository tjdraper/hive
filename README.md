# Hive

Hive backs up servers. It runs in the background on a Mac, pulls directories over rsync and SSH and dumps MySQL, MariaDB, and Postgres databases, and keeps them as incremental snapshots on a drive attached to that Mac. It also keeps your servers' CPU, memory, disk, network, process, and container figures, sent by a small program on each server called Scout.

Beekeeper is the manager app for Mac, iPad and iPhone. One Beekeeper can manage several Hives.

- Snapshots are ordinary folders you can browse in Finder. Unchanged files are hard links to the previous snapshot, so they take no extra space.
- Each job keeps one snapshot from each of its newest days and months, with an optional space limit for each server.
- Databases can run on the server or in Docker containers, found by their Swarm or Compose service name.
- Email alerts for failed backups, a missing drive, overdue jobs, changed host keys and low space.
- Live progress, a job log, and an audit log of every change.
- A live dashboard of every server's metrics, and a year of history for each, with email when a server stops reporting or runs short of disk, memory, or CPU. See [Server metrics](#server-metrics).

Hive needs macOS 26 or later. Beekeeper needs macOS, iOS, or iPadOS 26 or later.

## Installing

Download `Hive-<version>.pkg` and `Beekeeper-<version>.zip` from the [latest release](https://github.com/tjdraper/hive/releases/latest) onto the Mac that will run Hive.

1. Open the package to install Hive. It asks for an administrator password.
2. Open Hive and choose **Turn On Hive**, then approve Hive in System Settings › General › Login Items. Hive starts at boot from then on, and runs as your user, not root.
3. Give the entry named **Hive** Full Disk Access in System Settings › Privacy & Security, so it can write to the backup drive. Hive's window has a button for each of these settings.
4. Unzip Beekeeper, move it to Applications and open it. On the Hive Mac it pairs with Hive by itself.
5. Beekeeper walks you through the rest: the recovery key, the backup drive and email.

**Save the recovery key in a password manager.** Beekeeper shows it once. Without it, Hive can't be brought back on another Mac with its settings and keys.

### The Hive Mac

- **Keep auto-login on.** macOS mounts external drives only once someone logs in, and Tailscale's Mac app only runs then. Hive itself starts at boot.
- **FileVault** works, but a Mac with FileVault on that restarts unexpectedly waits at the unlock screen, and Hive doesn't run until someone unlocks it. For planned restarts, `sudo fdesetup authrestart` skips that.
- **Don't let it sleep.** Jobs missed while it slept run once it wakes. Hive warns when the Mac is set to sleep.
- **Back the Hive Mac up**, with Time Machine, Arq or similar. Hive doesn't back up its own Mac or its drive. Its data folder, `~/Library/Application Support/Hive/`, holds the configuration and copies of the recovery file.
- **Leave `Metrics/` in that folder out of those backups.** It changes every 10 seconds, so each backup would copy it whole. Hive excludes it from Time Machine itself; exclude it by hand in Arq and other tools. Losing it loses only metrics history, never configuration.
- **To change the account Hive runs as**, log in as that account and run `sudo /Applications/Hive.app/Contents/MacOS/HiveDaemon reset-user`.

### The backup drive

The drive must be **APFS (Case-sensitive)**. Linux servers can have `Foo.jpg` and `foo.jpg` in one folder, and a case-insensitive drive keeps only one of them. You don't have to erase an existing APFS drive: in Disk Utility, select it and choose Edit › Add APFS Volume, with the format APFS (Case-sensitive).

Hive knows the drive by its volume ID, not its name, and never writes while it isn't mounted.

### Snapshots

Each run makes a folder at `Hive/<server>/<job>/<date and time>/` on the drive, with directories under `files/`, database dumps under `databases/`, and a `manifest.json`.

**Copy files out of a snapshot. Never edit them where they are.** A file that didn't change between runs is one file shared by every snapshot that has it, so editing it in place changes it in all of them.

Owners and groups are kept as extended attributes on each file, since Hive runs as a normal user and can't set them.

### Servers

Each server needs `rsync` 3 and SSH access for a user that can read what you back up. Databases in Docker need that user to be able to run `docker`.

When you add a server, Beekeeper shows its host key fingerprint to confirm, and the public half of the SSH key Hive made for it, to add to the server's `~/.ssh/authorized_keys`. Each server gets its own key.

If a server's host key changes, its backups stop and Hive emails you daily until you confirm the new key in Beekeeper.

### Other devices and the network

Hive always listens on `127.0.0.1`, for Beekeeper on its own Mac. To reach it from other devices, add one of the Mac's addresses in the Hive's network settings in Beekeeper, such as its Tailscale address, or all of them. The port is 4483.

To pair another device, choose **Pair a Device…** under Devices in Beekeeper on a paired device, then scan the QR code or paste the pairing code on the new one.

To reach Hive from the internet, forward its port, or use a tunnel that passes TCP straight through. TLS has to end at Hive, never at a proxy in front of it: Beekeeper checks that it is talking to Hive's own key and refuses anything else. Tailscale or another VPN is still the better choice.

See [SECURITY.md](SECURITY.md) for how connections, devices and secrets are protected.

### Restoring on a new Mac

Install Hive and Beekeeper on the new Mac as above, and restore the backup drive from its own backup if it was lost. In Beekeeper, choose **Restore from a Recovery File…**, pick the newest recovery file, and enter the recovery key. Then choose the backup drive again. Hive keeps the same ID, takes over the snapshots on the drive, and waits for you to start retention and quotas, in case a restored drive lost its hard links.

Other devices have to pair again, since the new Mac has a new key, and each server's Scout has to enroll again (see [Server metrics](#enrolling-again)). Metrics history isn't in recovery files, so it starts afresh.

## Server metrics

Scout is one program, `hive-scout`, that runs on each server as a service. Every 10 seconds it reads the server's figures and sends them to one Hive. Beekeeper's Metrics dashboard shows every server reporting to the Hive, with a page of history for each. The Hive Mac reports itself with nothing to install; **Read the Hive Mac's Metrics** in the Hive's settings turns that off.

Scout runs on Linux on x86_64 or aarch64, under systemd or OpenRC (Alpine), as one static binary with nothing to install alongside it, and on macOS 26 or later.

### What Scout reads

- CPU, split into user, system, I/O wait, and steal, with load averages and the number of cores
- Memory, available memory and cache, swap, and pages swapped in and out
- The kernel's pressure figures for CPU, memory, and I/O, where the kernel has them
- Each local filesystem's space and inodes, and each disk's reads, writes, and how busy it was. Network and memory filesystems are left out.
- Each real network interface's traffic, errors, and drops
- The busiest processes by CPU and by memory, grouped by command and user, so forty `php-fpm` workers show as one line
- Each Docker container's and systemd service's CPU, memory, I/O, and process count, from their cgroups. Scout never talks to Docker. Hive names containers with `docker ps` over SSH where its SSH user can run `docker`; otherwise they show by short ID.
- Uptime, the distribution, the kernel, and Scout's version

Where `/proc` is mounted with `hidepid`, Scout can't see other users' processes, and sends everything else.

### What it costs

- **CPU:** about 0.1% of one core, measured on servers with a few hundred processes
- **Memory:** about 22 MB resident
- **Disk:** no writes while running, apart from the system journal when something goes wrong
- **Network:** one TLS connection to Hive, a few KB every 10 seconds

Under systemd it's held to `CPUQuota=5%` and `MemoryMax=64M`, at nice 10 and the idle I/O class, so a fault in Scout can't slow the server. OpenRC gets the same where the server's cgroups allow it. On a Mac, launchd runs it at the lowest priority, with no caps.

Hive keeps 10-second samples for a day, per-minute figures for a week, and hourly ones for a year: about 30–40 MB for each server, and 20–25 MB more for one running 50 containers.

### Hive has to be reachable

Scout connects to Hive on Hive's port, at the Hive's addresses for other devices, and pins Hive's key as Beekeeper does. So Hive has to listen on an address your servers can reach, such as its Tailscale address: in the Hive's settings in Beekeeper, choose it under **Network**, and add it to **Addresses for Other Devices** before enrolling a Scout.

While Hive can't be reached, Scout keeps the last hour of samples, and each minute's figures for the 23 hours before that, and sends them once it can.

When the Hive's addresses change, **Give Scout the Hive's Addresses** on a server's metrics passes them to its Scout, where Hive can manage it. Otherwise, enroll it again.

### Installing Scout

On a server's page in Beekeeper, choose **Add Metrics…**. It asks for Touch ID, Face ID, or your password, since it gives the server access to the Hive, and makes an enrollment code that works once and expires in 15 minutes. Where Hive signs in to the server over SSH, Beekeeper checks the server first and offers one of:

- **Install,** when Hive signs in as root or as a user with passwordless `sudo` or `doas`. Hive sends the binary `Hive.app` carries over SSH, so the server needn't reach GitHub.
- **A command to run once as root,** when it doesn't, saying why.

A server Hive doesn't sign in to, such as one added only for metrics, always gets the command. It downloads the binary for the server's CPU from the GitHub release into a temporary folder, stops unless it matches the SHA-256 built into Beekeeper, and installs it, with the code on standard input so it never shows in `ps`. Paste it into a root shell, such as `sudo -i`. If the server mounts `/tmp` with `noexec`, run `export TMPDIR=/root` first.

Installing:

- copies the binary to `/usr/local/bin/hive-scout`
- creates a `hive-scout` system user (`_hive-scout` on a Mac) and a state folder only it can read, `/var/lib/hive-scout` (`/Library/Application Support/Hive Scout/` on a Mac)
- enrolls, making the Scout's own key in that folder
- writes and starts the service: a systemd unit, an OpenRC script, or a LaunchDaemon

On a Mac, Hive installs over SSH where Remote Login is on. launchd starts Scout as root, since only root can read other users' processes there, but that process only takes samples. It hands each one to a second process running as `_hive-scout`, which holds the key and talks to Hive.

### The `sudo` rule

When Hive's SSH user has no root access, Beekeeper's command adds `--ssh-user <name>`, which lets that user run Scout's management command as root and nothing else. For a user named `deploy`, Scout writes `/etc/sudoers.d/hive-scout`, checked with `visudo -c` first:

```
Defaults!/usr/local/bin/hive-scout !requiretty
deploy ALL=(root) NOPASSWD: /usr/local/bin/hive-scout manage
```

On a server with `doas` and no `sudo`, such as Alpine, it writes `/etc/doas.d/hive-scout.conf` instead:

```
permit nopass deploy as root cmd /usr/local/bin/hive-scout args manage
```

`hive-scout manage` takes no arguments and reads one request from Hive: report Scout's status, update it to a newer signed release, enroll it again, give it the Hive's new addresses, or uninstall it. So from then on, Beekeeper updates and uninstalls Scout itself. [SECURITY.md](SECURITY.md) says what that lets someone who took over the Hive do.

### Updating

Scout has a version of its own, raised only when Scout changes, so not every Hive release means updating your servers. When `Hive.app` carries a newer Scout, the server's metrics say so. **Update Scout** there, or **Update All** under Servers on the Hive's overview, updates over SSH. Where Hive can't manage Scout, Beekeeper shows a command to run as root, which keeps the enrollment.

The installed Scout checks every update itself: signed with the release key, for its own CPU, matching its hash, and newer than itself. Scout never updates itself.

Hive accepts Scouts one protocol version behind its own, so updating can wait until it suits you.

### Enrolling again

Restoring the Hive on a new Mac, or Regenerate Identity, gives Hive a new key, and every Scout stops sending, since it pinned the old one. Each keeps its samples meanwhile. The server's metrics say its Scout has to enroll again: **Enroll Scout Again…** sends it a new code over SSH where Hive can manage Scout, or shows the command to run as root.

### Removing Scout

**Uninstall Scout…** on a server's metrics removes Scout, its service, its user, its state folder, and its rule, over SSH where Hive can manage it. Otherwise, **Remove Metrics…** stops Hive accepting the server's figures at once, and shows the command that uninstalls it:

```
sudo /usr/local/bin/hive-scout uninstall
```

Figures already kept stay until they age out. Removing the server deletes them.

### Alerts

Hive emails when a server stops reporting for 3 minutes; a disk or its inodes pass 90% or will fill within a week; memory runs short; CPU, steal, or load stays high; its clock runs so far ahead that Hive refuses its samples; or it restarts. When several servers stop at once, that's one email, since Hive's own connection is the likelier cause. **Change Alert Limits…** on a server's metrics sets its limits.

## Beekeeper on iPhone and iPad

There are no published iPhone or iPad builds as getting the app through app store approval sounds like a nightmare. But, you can build Beekeeper yourself. It pairs with any Hive, including one installed from the published builds.

Builds signed with a free Apple account stop opening after 7 days. Running from Xcode again renews them. With a paid account, a TestFlight build lasts 90 days. Hive emails before a build expires, and Beekeeper's device list shows when each one does.

## Building

You need Xcode 27.2, the version Hive is developed with, and an Apple Developer account.

1. Copy `Configuration/Signing.template.xcconfig` to `Configuration/Signing.local.xcconfig`, which git ignores, and fill in your team ID and a bundle ID prefix, such as `com.example`. Leave the update settings empty unless you publish your own builds.
2. Run `Scripts/build-rsync.sh`. Hive bundles rsync 3, built from source, and Xcode won't build Hive until it's there.
3. Make Scout's development key, as [Scripts/README.md](Scripts/README.md#scouts-update-keys) describes, and run `Scripts/build-scout.sh`. It builds Scout for Linux in Docker, which has to be running, and for macOS, and signs both. `Hive.app` carries the binaries, so Xcode won't build Hive until they're there.
4. Open `Hive.xcodeproj`. Xcode asks you to trust the SwiftLint plugin the first time, and `xcodebuild` won't build until you have.

`Scripts/build-and-test.sh` builds everything and runs the tests, and fails on any warning. It also fails when the third-party notices in the apps' About panels no longer match the packages they link. After adding or updating a package, run it, then `Scripts/write-third-party-notices.sh`.

Hive itself has to be installed to run, owned by root, from a Developer ID build, which needs a paid account. `Scripts/install-test-build.sh --mac-installed` builds both Mac apps and installs them in `/Applications`. Beekeeper only pairs itself with a Hive on the same Mac when both come from the same developer team, so a Hive you build needs a Mac Beekeeper you built too. On other devices, any Beekeeper can pair.

## License

Hive and Beekeeper are under the [MIT License](LICENSE).

`Hive.app` includes [rsync](https://rsync.samba.org), unmodified, as a separate program under the GNU General Public License version 3. Its license is in [`ThirdParty/rsync/`](ThirdParty/rsync/) and in `Hive.app` at `Contents/Resources/rsync/COPYING`. `Scripts/build-rsync.sh` names the exact source it's built from.

The other third-party software in each Mac app, with its licenses, is listed in the app's About panel.
