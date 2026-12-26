# Boot order

`cmu-re-boot-order` · Revised Store package · Mazda CMU150, firmware 74.00.324A

Reorders the service start so the Home screen, Android Auto and CarPlay come sooner: the update and resource services Android Auto needs start early, Android Auto no longer waits for Bluetooth, MMUI no longer waits for the radio and AUX services, navigation starts after CarPlay, and diagnostics, the display link, USB music, DAB and AUX start after the Home screen. The device manager and Android Auto run on the second CPU core, which has spare time during boot. iPhone audio over Bluetooth keeps working with the new order.

## Why

The stock service order is not built for a fast Home screen or a fast phone projection: Android Auto waits for Bluetooth, MMUI waits for the radio and AUX services, navigation starts before CarPlay, and diagnostics, the display link, USB music, DAB and AUX all start in the busiest seconds of the boot. This package moves what Android Auto and CarPlay need forward and what nobody looks at during boot back, and puts the device manager and Android Auto on the second CPU core, which has spare time then.

With the new order the device manager starts before the Bluetooth connection service. Its Bluetooth transport (`/jci/lib/libjcibcacomm.so`) asks that service for the hands-free, audio and iAP service ids only once, at start-up; asked too early, it gets 0 for all three and never asks again. A connecting iPhone then never gets its iAP session over Bluetooth, and its Bluetooth audio stays silent. The package therefore loads the transport through a small wrapper library (`src/btids.c`) that replaces a 0 reply with the stock id of that service (hands-free 1, audio 2, iAP 8, as in `/jci/bds/BdsConfiguration.xml`). A non-zero reply is passed through unchanged.

The Android Auto service (`jciAAPA`) creates its session with the Android Auto receiver (`aap_service`) once, at start-up. A request sent while the receiver is still creating its message queues is lost, and the stock service does not repeat it: `aap_create_session` returns 262, but the stock retry loop only handles 260 and 269. Android Auto then cannot start until the next reboot. A second wrapper library (`src/aa-retry.c`) reports 262 as 260, at most twice, so the stock loop repeats the request. It also calls through the wrapper of `cmu-re-aa-hud` when that package is installed.

## What it changes

| File | How | Why |
|---|---|---|
| `/jci/sm/sm.conf` | xml-node | service start reordered for a sooner Home screen, Android Auto and CarPlay |
| `/jci/sm/sm_WCP.conf` | xml-node | service start reordered for a sooner Home screen, Android Auto and CarPlay |
| `/etc/devmgr_config_master.xml` | 3way | device manager loads the Bluetooth transport through the wrapper |
| `lib/libcmure-btids.so` | new, package directory | wrapper that fills in the stock Bluetooth service ids |
| `lib/libcmure-aa-retry.so` | new, package directory | wrapper that lets the Android Auto service repeat a lost session request |

`xml-node` edits address single nodes by XPath; `3way` edits are small diffs against the stock file. The Store merges them with every other installed package, refuses a real clash, and takes them back out on uninstall. No stock file is replaced as a whole.

## Install and uninstall

Install from the Revised Store app on the unit, then restart. Uninstall the same way: after the restart the unit behaves as stock again.

Safety: every change is recorded in the Store's vanilla index, so the boot-loop tripwire reverts it on its own if the unit fails to boot several times in a row. No package edits the boot script above the tripwire line.

## Requires

- `cmu-re-store (>= 1.21.5.5)`

## Part of

- `cmu-re-speedup-boot`

## Develop

```sh
sh test/run.sh                                  # manifest and payload checks
sh tools/build-btids.sh                         # host test + ARM build of the wrapper (needs zig 0.14)
sh tools/build-aa-retry.sh                      # the same for the Android Auto session retry
sh tools/mkpkg.sh <version> <rvp-pack> out.rvp   # build the .rvp
```

Releases: a `dev/vN` tag on `develop` gives a dev prerelease, a `vN` tag on `main` a release; CI packs the `.rvp` and attaches it to the GitHub release.
