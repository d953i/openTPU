# openFPGALoader for Windows, with SQRL FK33 / FK35 support

`openFPGALoader.exe` is [openFPGALoader](https://github.com/trabucayre/openFPGALoader) v1.2.0 at upstream commit
`ea44bb1beab9057da40815ef34df3e5b05938e76` (2026-11-28) with
[boards/sqrl-fk/openfpgaloader/sqrl-fk33-fk35.patch](../../../boards/sqrl-fk/openfpgaloader/sqrl-fk33-fk35.patch).
It's a single static 64-bit executable, so it needs no MSYS2 and no DLLs. The openTPU flash scripts
(`boards\sqrl-fk\windows\1-flash-fk33-openfpgaloader.cmd`, `...-fk35-...`) use it; how to set up and use it:
[boards/sqrl-fk/openfpgaloader/README.md](../../../boards/sqrl-fk/openfpgaloader/README.md).

Rebuild it on Linux or WSL with `bash boards/sqrl-fk/openfpgaloader/build.sh windows` (MinGW-w64 cross-compile; the
build downloads and builds libusb and libftdi).

| File | SHA-256 |
|---|---|
| openFPGALoader.exe | `C8BAA830C714AF460D615D1BA53C600A61C9D456F2B0EFE45DA6EE8929DC5739` |

Licenses: openFPGALoader is Apache-2.0. The executable statically links libusb-1.0 and libftdi1 (both LGPL-2.1) and
zlib (zlib license). Their sources are what `build.sh windows` downloads, and rebuilding with it relinks them.
