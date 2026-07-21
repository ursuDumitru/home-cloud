# Feature 0000 storage regression tests

These read-only shell checks validate the live storage mount and its persistent
`/etc/fstab` configuration. They load private paths from the ignored root `.env`
and deliberately avoid printing those values.

From the repository root, run:

```bash
bash test/regression/feature-0000/run.sh
```

The scripts do not mount, unmount, repair, create, modify, or delete storage data.
A failed check exits nonzero and prints a description that does not include the
private mount path, media path, UUID, or device name.

