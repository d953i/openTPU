# Flashing the SQRL FK33 / FK35 with openFPGALoader (no Vivado)

[openFPGALoader](https://github.com/trabucayre/openFPGALoader) is a small open-source programmer. With the change in
this folder it writes the prebuilt openTPU images (`prebuilt/sqrl-fk33/a3`, `prebuilt/sqrl-fk35/r16`) to the card's
two QSPI flashes over its built-in JTAG, the micro-USB port, on Windows and Linux. Vivado isn't needed at all.

| What | Where |
|---|---|
| Windows step script | `boards\sqrl-fk\windows\1-flash-fk33-openfpgaloader.cmd` (FK35: `...-fk35-...`) |
| Linux step script | `bash boards/sqrl-fk/linux/1-flash-fk33-openfpgaloader.sh` (FK35: `...-fk35-...`) |
| openFPGALoader for Windows | `prebuilt/openfpgaloader/windows/openFPGALoader.exe` (built by `build.sh windows`) |
| openFPGALoader for Linux | `bash boards/sqrl-fk/openfpgaloader/build.sh` → `build/openfpgaloader-linux/openFPGALoader` |
| The change to openFPGALoader | `sqrl-fk33-fk35.patch` (offered upstream; base commit in `build.sh`) |
| SPI bridges (loaded into the FPGA while it writes the flashes) | `spiOverJtag_xcvu33p-fsvh2104.bit.gz`, `spiOverJtag_xcvu35p-fsvh2104.bit.gz` |
| JTAG driver on Windows: show / back to FTDI's for Vivado | `jtag_driver.ps1` / `jtag_driver.ps1 -Ftdi` |

A stock openFPGALoader doesn't do this yet. It has no FK35 part (xcvu35p), it can't reach the flashes of a VU33P
(see "What the patch changes"), and it writes a second flash only on a few other boards. Once a release includes the
patch, a stock `openFPGALoader -b sqrl_fk33` does the same as the scripts.

## Windows

1. **Once: the WinUSB driver on the card's JTAG.** openFPGALoader talks to the card's FT2232H through WinUSB, not
   FTDI's driver (the one Vivado uses):
   1. Download Zadig from <https://zadig.akeo.ie> and run it.
   2. Choose **Options > List All Devices**.
   3. Pick **SQRL FK (Interface 0)** in the list, *not* Interface 1 (the card's serial port). The USB ID must read
      `0403 6010 00`.
   4. Set the target driver to **WinUSB** and click **Replace Driver**.

   `powershell -ExecutionPolicy Bypass -File boards\sqrl-fk\openfpgaloader\jtag_driver.ps1` shows which driver the
   card's JTAG has.
2. **Flash:** double-click `boards\sqrl-fk\windows\1-flash-fk33-openfpgaloader.cmd` (or the `fk35` one) and allow
   administrator rights. It turns the card's PCI device off and loads the SPI bridge. Then it writes and verifies
   both flashes and reboots the FPGA from them. Last, it restarts the card's PCIe root port so Windows sees the new
   design. Then shut the PC down, start it again, and go on with `2-install-driver.cmd`
   ([docs/sqrl-fk-quickstart.md](../../../docs/sqrl-fk-quickstart.md)).
3. **To use Vivado again** (for example `1-flash-fk33.cmd`), give the JTAG back to FTDI's driver from an
   administrator PowerShell:
   `powershell -ExecutionPolicy Bypass -File boards\sqrl-fk\openfpgaloader\jtag_driver.ps1 -Ftdi`

## Linux

1. **Once: build openFPGALoader with the patch.** It installs nothing system-wide:

   ```bash
   sudo apt install git cmake g++ pkg-config libftdi1-dev libusb-1.0-0-dev libhidapi-dev zlib1g-dev libudev-dev
   bash boards/sqrl-fk/openfpgaloader/build.sh
   ```

2. **Flash:** `bash boards/sqrl-fk/linux/1-flash-fk33-openfpgaloader.sh` (or `fk35`). It asks for `sudo`
   unless openFPGALoader's udev rule (`99-openfpgaloader.rules`) is installed. libftdi detaches the `ftdi_sio`
   serial driver from the JTAG port by itself. Then power the PC off and on, and run `2-setup.sh`. After that,
   `otpu-setup --rescan` is enough after a reflash.

## Directly with openFPGALoader

```bash
openFPGALoader -b sqrl_fk33 -B boards/sqrl-fk/openfpgaloader/spiOverJtag_xcvu33p-fsvh2104.bit.gz \
    -f --verify --target-flash both \
    --bitstream prebuilt/sqrl-fk33/a3/otpu_primary.mcs --secondary-bitstream prebuilt/sqrl-fk33/a3/otpu_secondary.mcs
openFPGALoader -b sqrl_fk33 --detect                      # the FPGA on the card's JTAG
openFPGALoader -b sqrl_fk33 -f --target-flash both --detect   # both flashes (loads the bridge)
openFPGALoader -b sqrl_fk33 --read-register BOOTSTS       # how the last boot from flash went
openFPGALoader -b sqrl_fk33 -r                            # reboot the FPGA from flash
openFPGALoader -b sqrl_fk33 otpu.bit                      # load a bitstream into the FPGA only (until power off)
```

`-B` points to the bridge in this folder. An openFPGALoader installed with the patch has the same bridges in its own
data folder and doesn't need it. With several cards on USB, `--usb-serial-num <serial>` picks one (the FT2232H's
serial, e.g. `153300001975`). `--freq` sets the JTAG clock (default 6 MHz).

## What the patch changes (openFPGALoader)

- `src/part.hpp`: the xcvu35p (IDCODE `0x04B71093`, 2 SLRs, 12-bit IR).
- `src/xilinx.cpp`:
  - The xcvu35p uses the xcvu7p's 12-bit instruction table, the same opcodes per Vivado's BSDL.
  - The 6-bit parts (xcvu3p, xcvu33p) use the 6-bit table. Before, every Virtex UltraScale+ part outside VU7P/VU19P
    got the VU9P's 18-bit, 3-SLR table. On a VU33P that sent USER1 as 0x24 instead of 0x02, so the SPI bridge never
    answered; CFG_IN/CFG_OUT/USERCODE were wrong as well.
  - Secondary-flash (SPIx8) writes are allowed on `xcvu33p-fsvh2104` / `xcvu35p-fsvh2104`.
- `src/board.hpp`: the boards `sqrl_fk33` / `sqrl_fk35` (FT2232H interface A, SPI flash).
- `spiOverJtag/`: constraints for both parts with the secondary flash on bank 65 (D04-D07 AV28/AW28/BB28/BC28,
  FCS2_B AW24, LVCMOS18), the bridges built with Vivado 2019.2, and the build.py / Makefile entries.
- Docs: `FPGAs.yml`, `boards.yml`, `vendors/xilinx.rst`.

Tested on an FK33 (engineering-sample xcvu33p) on Windows (2026-11-28), with `1-flash-fk33-openfpgaloader.cmd`'s
script:
- Both flashes were detected, and the a3 image was written to both and read back in 4 min 45 s.
- The FPGA booted from flash (STAT Done, BOOTSTS valid, no CRC error).
- The card came back on PCIe at Gen3 x4 without a restart, and `4-selftest.cmd` reported ALL PASS.

Unpatched upstream reads the VU33P's STAT as 0x20 and its flashes as JEDEC 0xff. The Linux build compiles and its
script runs up to the cable. The FK35 build has its bridge but hasn't run on a card yet.

## Licenses

openFPGALoader and its SPI bridge sources are Apache-2.0. `openFPGALoader.exe` is statically linked with libusb-1.0
and libftdi1 (LGPL-2.1) and zlib. `build.sh windows` rebuilds it from source, so you can relink it with other library
versions.
