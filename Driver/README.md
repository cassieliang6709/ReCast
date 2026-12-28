# vRemote Driver HAL builder

This is the reproducible driver builder used by vRemoter.
Doubao filters CoreAudio devices whose transport type is `virtual`, so the
generated device uses a USB transport identity while remaining a user-space
HAL plug-in.

The build script:

1. copies the installed `BlackHole2ch.driver` into this folder;
2. gives the copy a distinct bundle ID, factory UUID, device UID, model UID,
   box name, and display name;
3. leaves the driver's outer Box transport as `virt`, but changes the actual
   audio Device transport to `usb ` in both Intel and Apple Silicon slices;
4. applies an ad-hoc local signature.

Supported BlackHole 2ch versions are 0.5.0, 0.6.0, 0.6.1, 0.7.0, and 0.7.1.
The factory UUID is read from the installed copy because every release changes
it. The two transport values also swapped places in 0.6.0, so the script keeps
a per-version table and stops on any version it does not list.

To check a new version without installing it, expand its package and run the
test. It builds a driver, loads it inside a test process, and compares the
names, UIDs, and transport types macOS would see:

```bash
pkgutil --expand-full BlackHole2ch-0.7.1.pkg expanded
./Driver/test-build-driver.sh expanded/BlackHole.pkg/Payload/BlackHole2ch.driver
```

It does not modify the installed BlackHole driver. The generated bundle is:

`build/vRemoteDriver.driver`

This remains a binary-patching build based on the locally installed universal
BlackHole 2ch driver. A future release should replace it with a source build
that has the same identifiers and transport setting.

`install-driver.sh` installs only the new side-by-side bundle and refuses to
overwrite an existing copy. `uninstall-driver.sh` removes only that bundle.
Both require administrator privileges.
