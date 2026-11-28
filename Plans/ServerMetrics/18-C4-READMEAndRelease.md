# C4. README and release

**Phase C — Alerts, Macs and release** · Mixed, 1 session, needs you

References like §2 point to [00-Info.md](00-Info.md).

- **README:** what Scout reads and costs (§3, §4); installing it from Beekeeper or by command, updating and removing it; the `sudo` rule and what it allows; that Hive has to listen on an address servers can reach; enrolling again after a restore or a new identity; and excluding `Metrics/` from Mac backups other than Time Machine (§6)
- **SECURITY.md:** what a Scout can and can't do (§1, §2), where its key lives and what root on a server can do with it, how the pasted command and updates are checked, and what the `sudo` rule lets Hive do
- **Release notes** for the version that ships it

- **A Developer ID Installer certificate on Ivy,** which signs the `.pkg`. Only the Application certificate is there (A5).
- **The first real servers,** which A4's test VMs couldn't stand in for: they're arm64 containers sharing one kernel. Check on real servers that the x86_64 binary installs and runs as a service; that Scout starts again after a real reboot; that systemd applies the unit's lockdown itself, which OrbStack turned off and A4's script turned back on; that OpenRC's CPU and memory caps apply on a real Alpine server, where OrbStack couldn't turn on their controllers; and that samples reach Hive over the tailnet, within §3's budget.
- **B9's checks on a real iPhone and iPad,** in [TestFlightChecks.md](TestFlightChecks.md), with a TestFlight build from the release commit against the released Hive. They waited for the release, since a TestFlight build ahead of it shows Update Hive for the installed 2026.4.

**Done when:** a release with Scout's binaries is published, and with your go-ahead, the published Beekeeper installs Scout on a real server both ways: from Beekeeper, and by its command; the checks above pass on at least one real server, and an Alpine one if you have it; and B9's TestFlight checks pass.

## Session 1

Done: the README's Server metrics section (what Scout reads and costs, Hive being reachable, installing both ways, the `sudo` and `doas` rules as written, updating, enrolling again, removing, alerts), `Metrics/` under backing up the Hive Mac, Scout in Building and in Restoring on a new Mac; SECURITY.md's Scout section; and release notes for 2026.5.

What was decided along the way:

- **SECURITY.md says plainly what the rule gives a Hive taken over by someone else:** uninstalling Scout, or enrolling it with a Hive of their own so its figures go there. New addresses alone can't, since the pin doesn't change.
- **The README suggests `export TMPDIR=/root`** before the pasted command on a server that mounts `/tmp` `noexec` (B2, B3's follow-up), since `mktemp -d` follows it. Not tried on such a server.

Left:

- A Developer ID Installer certificate on Ivy (Scripts/README.md, One-time setup).
- Committing these docs and pushing `main`, which `Scripts/release.sh 2026.5` needs: a clean tree, in step with `origin/main`. The release notes may stay uncommitted.
- The release, the real-server checks, and B9's TestFlight checks, as above.
