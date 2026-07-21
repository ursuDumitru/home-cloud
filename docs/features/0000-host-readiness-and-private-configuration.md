# Feature 0000: Host readiness and private configuration

- Status: Complete
- Started: 2026-07-19
- Completed: 2026-07-21
- Application code expected: No

## Goal

Prepare a stable, private, LAN-only host on which later Home Cloud features can
run. Keep installation-specific configuration outside the public Git tree.

## Status legend

- `[x]` Done and supported by current evidence.
- `[ ]` Not done or not verified.
- **Blocked** means an explicit approval, reboot, downtime window, router action,
  or healthy dependency is required.

## 1. Public repository configuration

- [x] Replace the root setup guide with a sanitized project overview.
  - Check: the public README uses variable names and placeholders.
  - Check: known private host values are absent from the current working tree.
- [x] Define a committed configuration template.
  - File: `docs/config/.env.example`.
  - Check: every value in the template is empty.
- [x] Create the real private configuration outside Git tracking.
  - File: root `.env`.
  - Check: `git check-ignore .env` succeeds.
  - Check: `.env` does not appear in `git status`.
- [x] Ignore common secret and generated files.
  - File: `.gitignore`.
  - Check: nested `.env` variants are ignored while `.env.example` remains
    eligible for version control.
- [x] Record Git-operation safety for agents.
  - Check: `AGENTS.md` forbids commits and pushes and requires explicit approval
    before staging.

## 2. Server identity and development access

- [x] Verify the active hostname and operating-system user.
  - Evidence: verified locally on 2026-07-15 and again on 2026-07-19.
  - Privacy: actual values remain only in the ignored `.env`.
- [x] Verify the repository root and current Git state.
  - Command: `git rev-parse --show-toplevel`.
  - Command: `git status --short --branch`.
- [x] Verify Codex availability in the remote login PATH.
  - Command: `command -v codex`.
  - Command: `codex --version`.
  - Evidence: the expected installation was found during the baseline audit.
- [x] Re-run the complete identity/development check after the final host reboot.
  - Verify hostname, user, repository root, Git state, Codex path, and version.
  - Do not copy private command output into committed documentation.
  - Evidence: hostname, user, repository root, Codex PATH, and Codex version all
    passed sanitized checks on 2026-07-21.

## 3. Persistent media storage

- [x] Identify the intended storage filesystem and mount.
  - Check the configured mount using `HOME_CLOUD_STORAGE_MOUNT` from `.env`.
  - Evidence: the expected ext4 filesystem, UUID-based persistent entry, capacity,
    and current mount were inspected during the baseline audit.
- [x] Recheck the previously unsafe live mount state.
  - Earlier evidence showed a read-only mount.
  - Evidence from 2026-07-20 shows ext4 mounted read/write with available space.
  - Persistent configuration validation completed without errors or warnings.
  - No offline repair was performed or is currently justified by these checks.
  - Reopen filesystem and device-health diagnosis if the mount returns to
    read-only or kernel I/O errors appear.
- [x] Add repeatable, privacy-safe mount regression checks.
  - Scripts: `test/regression/feature-0000/`.
  - Check the live source, ext4 type, read/write options, capacity, and media-root
    placement.
  - Check persistent configuration validity, ext4 type, options, UUID, and device
    agreement with the live mount.
  - Do not print private paths, UUIDs, or device names.
  - Manual command: `bash test/regression/feature-0000/run.sh`.
  - Evidence: a manual run on 2026-07-20 passed every live and persistent mount
    check.
- [x] Verify persistent read/write mounting.
  - Current evidence: the live read/write mount and persistent configuration both
    pass the Feature 0000 regression suite.
  - Reboot the server.
  - Run `bash test/regression/feature-0000/run.sh` after reconnecting.
  - Check device, filesystem, UUID, target, and mount options.
  - Confirm the live options include read/write.
  - Confirm the configured persistent mount entry still matches the filesystem.
  - Evidence: the regression suite passed after reboot on 2026-07-21.
- [x] Create the dedicated Home Cloud application directory.
  - Use `HOME_CLOUD_MEDIA_ROOT`, not the whole storage mount.
  - Define the service user/group and least-privilege directory modes first.
  - Do not change ownership of the entire SSD.
  - Implementation: `scripts/setup-host.sh` creates or validates a dedicated
    non-login system user and group, then creates only the configured media
    directory with mode `0750`.
  - Safety: setup rejects unsafe paths and incompatible existing identities and
    verifies that the storage mount-root ownership and mode remain unchanged.
  - Evidence from 2026-07-21: the full regression suite verified the dedicated
    non-login identity, media-directory location, ownership, group, mode `0750`,
    and that the service user does not own the storage mount root.
- [x] Prove safe application-directory access.
  - Create, sync, read, compare, and remove a test file.
  - Verify free space before and after.
  - Verify that access outside the application directory is not granted merely
    for convenience.
  - Implementation: `scripts/setup-host.sh` runs the file lifecycle as the
    non-login service user and proves that the same user cannot create a file
    directly in the storage mount root.
  - Evidence from 2026-07-21: the idempotent setup completed successfully,
    including create, sync, read, exact-content comparison, and removal as the
    service user; direct writes to the storage mount root were denied; and the
    mount-root ownership and mode remained unchanged.

## 4. Stable LAN identity

- [x] Record the intended LAN, router, and current Wi-Fi interface values in the
  ignored `.env`.
  - Evidence: the current interface MAC was read locally on 2026-07-19.
  - Caveat: current does not yet mean stable.
- [x] Verify Wi-Fi MAC stability across reboot and reconnection.
  - Inspect the active NetworkManager connection's MAC-randomization settings.
  - Disconnect/reconnect Wi-Fi and compare the active MAC.
  - Reboot and compare it again.
  - Evidence: the active Wi-Fi MAC matched the pre-reboot value stored in `.env`
    after the successful reboot on 2026-07-21.
- [x] Verify the router DHCP reservation.
  - Bind the verified stable Wi-Fi MAC to the intended LAN address.
  - Reconnect and reboot, then confirm the same address is leased.
  - Evidence: router screenshots reviewed on 2026-07-21 show an enabled binding
    for Home Cloud and a matching active lease after reboot.
- [x] Verify local-network reachability after reboot.
  - Connect using the private SSH alias from the administration computer.
  - Confirm the server is reachable from the intended home network.
- [x] Confirm that the router has no IPv4 port-forwarding path for Home Cloud.
  - Confirm no router port forwarding exposes the server externally.
  - Evidence: router screenshots reviewed on 2026-07-21 show no configured manual
    forwarding rule, DMZ disabled with no host, and UPnP disabled.
  - If the WAN later enables IPv6, verify its inbound firewall or pinhole rules
    separately because IPv4 NAT forwarding does not govern IPv6 exposure.

## 5. SSH and firewall hardening

- [x] Confirm that OpenSSH is installed and remote access is available.
  - Evidence: remote development uses the configured SSH alias.
- [x] Confirm that UFW is active and an OpenSSH rule exists.
  - Evidence: supplied server baseline.
  - Caveat: the exact live rule scope still requires privileged verification.
- [x] Verify key-based recovery before disabling password access.
  - Open a second SSH session using the dedicated key.
  - Keep the first session open until configuration validation and reconnection
    succeed.
- [x] Verify and apply the intended effective SSH policy. **Blocked: privileged
  access is required.**
  - Disable root login.
  - Disable password and keyboard-interactive authentication.
  - Enable public-key authentication.
  - Restrict allowed users deliberately.
  - Validate configuration before reload.
  - Reconnect with the key after reload.
- [x] Verify firewall scope.
  - Inspect numbered rules and default policies.
  - Restrict application and administration access to the intended LAN where
    practical.
  - Confirm there is no direct router exposure.
  - Evidence from 2026-07-21: UFW is active with logging enabled, denies incoming
    and routed traffic by default, and allows outgoing traffic by default.
  - Evidence from 2026-07-21: the final inbound rule set contains only an
    interface-bound SSH rule restricted to the home LAN subnet. The previous
    broad IPv4 and IPv6 OpenSSH rules were removed.
  - Evidence from 2026-07-21: SSH listens on all IPv4 and IPv6 addresses; other
    observed TCP services listen only on loopback, while Avahi listens for mDNS.
  - Evidence from 2026-07-21: the router has no configured IPv4 port-forwarding
    rule or DMZ host, and UPnP is disabled.

## 6. Power, suspend, and lid behavior

- [x] Decide the intended lid behavior while connected to power and while on
  battery.
  - Prefer the smallest configuration change that keeps the server available.
  - Document how to reverse the choice.
- [x] Verify effective suspend and hibernate configuration. **Blocked: privileged
  configuration may be required.**
  - Inspect logind lid settings and systemd sleep target state.
  - Close the lid for a controlled test while maintaining another way to recover.
  - Confirm network and SSH remain available for the agreed test duration.
- [x] Verify behavior after reboot.
  - Repeat the lid and idle test.
  - Confirm settings survive upgrades and reboot through supported configuration.

## 7. Final reboot acceptance test

- [x] Reboot the server with the lid closed.
- [x] Confirm server identity and stable LAN reachability.
- [x] Connect using the private SSH alias and key.
- [x] Confirm the intended firewall policy is effective.
  - Evidence: a new SSH connection succeeded after the broad IPv4 and IPv6
    OpenSSH rules were removed, leaving only the LAN-scoped rule.
- [x] Confirm the storage filesystem is mounted read/write.
- [x] Confirm the dedicated application directory passes its write/read/remove
  test without whole-disk ownership changes.
- [x] Confirm lid and idle behavior match the agreed policy.

## Completion criteria

Feature 0000 is complete only when:

- every unchecked task above is completed or explicitly removed through a
  documented scope decision;
- the final reboot acceptance test passes;
- sanitized evidence is recorded in this feature file;
- the host is ready for later services to write only inside the dedicated
  application directory;
- no private configuration is added to Git.

## Regression testing

Feature 0000 introduces the project-wide regression-test entry point:

```bash
bash test/regression/run.sh
```

The general runner discovers each `test/regression/feature-NNNN/run.sh` suite in
feature-number order. A feature may implement its checks in any suitable language;
the only shared contract is the `run.sh` entry point and its exit status:

- `0` means the feature regression suite passed.
- Any nonzero value means at least one check failed.

### Feature 0000 coverage

The Feature 0000 suite is read-only and checks:

- private storage variables are configured without printing their values;
- the configured storage location is an active block-device mount;
- the live filesystem is ext4 and mounted read/write;
- available storage capacity is reported;
- the media root is a dedicated path below the mount root;
- persistent mount configuration is valid and does not request read-only mode;
- live and persistent filesystem UUIDs match;
- live and persistent sources resolve to the same device.
- the active LAN interface and its connected IPv4 subnet can be detected without
  printing either value.
- the dedicated service identity, non-login shell, media-root path, ownership,
  group, mode, and separation from storage mount-root ownership are verified.

The regression suite does not mount, unmount, repair, create, modify, or delete
storage data. The separately invoked `scripts/setup-host.sh` performs one
temporary file lifecycle test as the service user and cleans up its probe files.
Its direct command remains useful while working only on this feature:

```bash
bash test/regression/feature-0000/run.sh
```

### Evidence

- [x] Bash syntax validation passed on 2026-07-20.
- [x] The direct Feature 0000 suite passed manually on the real host on
  2026-07-20.
- [x] Run `bash test/regression/run.sh` manually on the real host after introducing
  the project-wide runner.
- [x] Run `bash test/regression/run.sh` again after the final host reboot.
  - Evidence: the user reported a successful post-reboot run on 2026-07-21.
- [x] Run `bash test/regression/run.sh` after creating the service identity and
  application media directory.
  - Evidence: all four Feature 0000 checks and the project-wide runner passed on
    2026-07-21.
