# Shell environment variables used by Home Cloud

## Why this came up

Private host values live in the ignored root `.env` file. Diagnostic commands
need those values without copying private paths and addresses into public docs.

## Mental model

A shell variable gives a temporary name to a value inside one terminal session:

```bash
MOUNT="$HOME_CLOUD_STORAGE_MOUNT"
```

`source .env` reads the assignments in `.env` into the current terminal. It does
not modify the filesystems named by those assignments. The variables disappear
when that shell session ends.

Commands normally produce no output when variable loading succeeds. Later
commands can use `$MOUNT` instead of repeating a private path.

## The storage preparation block

Run this once from the repository root in the same SSH terminal that will run the
following diagnostic commands:

```bash
cd /home/ursu/projects/home-cloud
set +x
source .env

MOUNT="$HOME_CLOUD_STORAGE_MOUNT"
MEDIA="$HOME_CLOUD_MEDIA_ROOT"
SOURCE="$(findmnt -n -o SOURCE --mountpoint "$MOUNT")"
```

- `cd` selects the repository so `.env` can be found.
- `set +x` prevents the shell from echoing expanded commands and private values.
- `source .env` loads local configuration into this terminal.
- `MOUNT` and `MEDIA` create shorter names.
- `findmnt` discovers which block-device partition provides the configured mount.

This block only reads configuration and mount information. It does not mount,
unmount, repair, create, or delete anything.

## Small checks

Confirm that configuration loaded without displaying its value:

```bash
test -n "$MOUNT" && echo "Storage mount configuration loaded"
test -n "$MEDIA" && echo "Media root configuration loaded"
test -n "$SOURCE" && echo "Mounted storage device found"
```

If the third message does not appear, stop: the configured storage filesystem was
not found at that mount point.

## Common mistakes

- Opening a new terminal and expecting the old shell variables to still exist.
- Running `cat .env`, `env`, or `set` and accidentally displaying private values.
- Typing `$MOUNT` inside single quotes, which prevents variable expansion.
- Assuming a command failed merely because successful variable assignment printed
  no output.

