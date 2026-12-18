# Raspberry Pi Zero 2 W — USB Serial Console Setup

Configure a Raspberry Pi Zero 2 W as a **USB Serial Console gadget** (`g_serial` / `/dev/ttyGS0`) directly from macOS by modifying only the FAT32 `bootfs` partition—no need to mount the Linux `rootfs` ext4 partition.

## Prerequisites

- **Raspberry Pi Zero 2 W**
- **microSD card** flashed with Raspberry Pi OS (using **Raspberry Pi Imager** with a **username and password** configured under OS Customisation, since modern Raspberry Pi OS has no default user)
- **Data-capable micro-USB cable** (charge-only cables will not work)
- `bootfs` partition mounted on macOS (typically `/Volumes/bootfs`)

## Usage

Run the setup script from this directory:

```bash
./setup-usb-console.sh
```

Or pass a custom mount path if `bootfs` is mounted elsewhere:

```bash
./setup-usb-console.sh /path/to/bootfs
```

The script is **idempotent** (safe to run multiple times) and creates one-time backups (`config.txt.bak` and `cmdline.txt.bak`) in the `bootfs` directory before making any changes.

## What the Script Changes

1. **`config.txt`**: Appends the following under `[all]` to force USB peripheral (gadget) mode:
   ```ini
   dtoverlay=dwc2,dr_mode=peripheral
   ```
2. **`cmdline.txt`**: Inserts the following immediately after `rootwait` while keeping `cmdline.txt` strictly on a single line:
   ```text
   modules-load=dwc2,g_serial systemd.wants=serial-getty@ttyGS0.service
   ```
   - `modules-load=dwc2,g_serial` loads the DWC2 USB controller and serial gadget kernel modules.
   - `systemd.wants=serial-getty@ttyGS0.service` starts a login prompt on `/dev/ttyGS0` at boot.

> **Note on conflicts:** If `cmdline.txt` already contains a different `modules-load=` parameter, the script exits with an error rather than overwriting it so you can merge `dwc2,g_serial` manually.

## Booting & Connecting from macOS

1. Eject the SD card safely:
   ```bash
   diskutil eject /Volumes/bootfs
   ```
2. Insert the SD card into the Raspberry Pi Zero 2 W.
3. Connect the data micro-USB cable from your Mac to the Pi's inner **`USB`** port (not **`PWR IN`**).
4. Wait ~30–60 seconds for the Pi to boot (first boot may take slightly longer).
5. Find the USB serial device and connect:
   ```bash
   ls /dev/cu.usbmodem*
   screen /dev/cu.usbmodem* 115200
   ```
   - Press **Enter** if the terminal is blank to bring up the login prompt.
   - To exit `screen`, press `Ctrl-A`, then `K`, then `Y`.

*(Optional)* Once logged in on the Pi, you can permanently enable the serial getty service in systemd:
```bash
sudo systemctl enable serial-getty@ttyGS0.service
```

## Note on USB Ethernet

This setup configures **USB serial console only** (`g_serial`). The legacy `g_serial` and `g_ether` kernel modules are mutually exclusive—only one can bind to the USB port at a time. If you later want **both** serial console and USB Ethernet simultaneously, you'll need to configure a `libcomposite` USB gadget via Linux ConfigFS (combining CDC ACM for serial and CDC ECM for Ethernet).

## Troubleshooting

- **No `/dev/cu.usbmodem*` device appears:**
  - Verify the cable is plugged into the inner **`USB`** port, not **`PWR IN`**.
  - Confirm you are using a **data-capable** micro-USB cable (many cables are power-only).
  - Wait a full 60 seconds on first boot for `cloud-init` / initial setup to finish.
- **Device appears, but no login prompt:**
  - Press **Enter** a couple of times in `screen`.
  - Check `cmdline.txt` is still a **single line** (Raspberry Pi's bootloader ignores any lines after the first).
- **Cannot log in:**
  - Modern Raspberry Pi OS requires setting a username and password in Raspberry Pi Imager before flashing.
