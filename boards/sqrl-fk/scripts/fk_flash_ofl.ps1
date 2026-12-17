# Flash a prebuilt SQRL FK33 / FK35 image (prebuilt/sqrl-fk33/a3, prebuilt/sqrl-fk35/r16: one plain bitstream in the
# card's two MT25QU256, dual QSPI) with openFPGALoader instead of Vivado, and bring the card back on Windows; step by
# step for anyone: docs/sqrl-fk-quickstart.md. In an ADMINISTRATOR PowerShell (boards\sqrl-fk\windows\
# 1-flash-fk33-openfpgaloader.cmd runs it):
#   powershell -ExecutionPolicy Bypass -File fk_flash_ofl.ps1 -Board fk33|fk35 [-Dir <folder with the .mcs>]
#       [-OpenFPGALoader <openFPGALoader.exe>] [-Serial <USB serial of the card's JTAG>] [-Freq <Hz>] [-SkipFlash]
# openFPGALoader: -OpenFPGALoader, else %OPENFPGALOADER%, else build\openfpgaloader-windows (boards/sqrl-fk/
# openfpgaloader/build.sh windows), else prebuilt\openfpgaloader\windows, else one on PATH or in MSYS2 that knows the
# boards (sqrl_fk33 / sqrl_fk35: openFPGALoader with boards/sqrl-fk/openfpgaloader/sqrl-fk33-fk35.patch).
# The card's JTAG (its micro-USB port, an FT2232H that reports "SQRL FK") needs the WinUSB driver on its interface 0
# for openFPGALoader (Zadig: boards/sqrl-fk/openfpgaloader/README.md); Vivado needs FTDI's driver back
# (jtag_driver.ps1 -Ftdi).
# Steps: disable the card's PCI device (1E24:1533) -> load the SPI bridge, write and verify both flashes, reboot the
# FPGA from them -> remove the device, restart its root port (the new design's BARs) and rescan, rebooting from flash
# again if Windows misses the card. Logs go to %TEMP%\fk_flash_ofl.
param(
    [Parameter(Mandatory = $true)] [ValidateSet('fk33', 'fk35')] [string] $Board,
    [string] $Dir = '',
    [string] $OpenFPGALoader = '',
    [string] $Serial = '',
    [string] $Freq = '',
    [string] $RootPort = '',
    [switch] $SkipFlash
)
$ErrorActionPreference = 'Stop'
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'run this in an Administrator PowerShell' }
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$ofl_board = "sqrl_$Board"
$part = @{ fk33 = 'xcvu33p-fsvh2104'; fk35 = 'xcvu35p-fsvh2104' }[$Board]
if (-not $Dir) { $Dir = Join-Path $repo (@{ fk33 = 'prebuilt\sqrl-fk33\a3'; fk35 = 'prebuilt\sqrl-fk35\r16' }[$Board]) }
$rel = (Resolve-Path $Dir).Path
foreach ($f in 'otpu_primary.mcs', 'otpu_secondary.mcs') { if (-not (Test-Path (Join-Path $rel $f))) { throw "$rel has no $f" } }
$bridge = Join-Path $repo "boards\sqrl-fk\openfpgaloader\spiOverJtag_$part.bit.gz"
if (-not (Test-Path $bridge)) { throw "no SPI bridge $bridge" }
$work = Join-Path $env:TEMP 'fk_flash_ofl'
New-Item -ItemType Directory -Force $work | Out-Null

# openFPGALoader that knows the board
function Test-Ofl([string] $exe) {
    if (-not $exe -or -not (Test-Path $exe)) { return $false }
    $boards = & $exe --list-boards 2>$null | Out-String
    return $boards -match "(?m)^\s*$ofl_board\s"
}
$cands = @($OpenFPGALoader, $env:OPENFPGALOADER,
           (Join-Path $repo 'build\openfpgaloader-windows\openFPGALoader.exe'),
           (Join-Path $repo 'prebuilt\openfpgaloader\windows\openFPGALoader.exe')) +
         @(Get-Command openFPGALoader.exe -All -ErrorAction SilentlyContinue | ForEach-Object Source) +
         @('C:\msys64\ucrt64\bin\openFPGALoader.exe', 'C:\msys64\mingw64\bin\openFPGALoader.exe',
           'C:\msys64\clang64\bin\openFPGALoader.exe')
$ofl = $cands | Where-Object { $_ } | Where-Object { Test-Ofl $_ } | Select-Object -First 1
if (-not $ofl) {
    $old = $cands | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
    if ($old) { throw "$old does not know the $ofl_board board: use prebuilt\openfpgaloader\windows\openFPGALoader.exe or build one (boards\sqrl-fk\openfpgaloader\README.md)" }
    throw 'openFPGALoader not found: prebuilt\openfpgaloader\windows\openFPGALoader.exe is missing (boards\sqrl-fk\openfpgaloader\README.md)'
}
"openFPGALoader: $ofl"

# the card's JTAG: interface 0 of an FT2232H reporting "SQRL FK", on WinUSB
$jtag = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like 'USB\VID_0403&PID_6010&MI_00*' } |
          Where-Object { (Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName DEVPKEY_Device_BusReportedDeviceDesc -ErrorAction SilentlyContinue).Data -eq 'SQRL FK' })
if (-not $jtag) { throw "no SQRL FK JTAG on USB: connect the card's micro-USB port to the PC (the card powered in its slot)" }
$winusb = @($jtag | Where-Object { (Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName DEVPKEY_Device_Service).Data -eq 'WinUSB' })
if (-not $winusb) {
    throw ("the card's JTAG has FTDI's driver (Vivado's); openFPGALoader needs WinUSB on it: run Zadig, Options > List All Devices, " +
           "pick 'SQRL FK (Interface 0)', WinUSB, Replace Driver (boards\sqrl-fk\openfpgaloader\README.md)")
}
$cable = @('-b', $ofl_board)
if ($Serial) { $cable += @('--usb-serial-num', $Serial) }
elseif ($winusb.Count -gt 1) { throw "several SQRL FK cards on USB: pick one with -Serial <its USB serial>" }
if ($Freq) { $cable += @('--freq', $Freq) }

function Run-Ofl([string] $name, [string[]] $more) {
    $log = Join-Path $work "$name.log"
    & $ofl @cable @more *> $log
    $rc = $LASTEXITCODE
    Select-String -Path $log -Pattern 'Detected:|JEDEC|Erasing|Verifying|Error|error|DONE|done' | Select-Object -Last 12 | ForEach-Object { Write-Host "  $($_.Line.Trim())" }
    if ($rc -ne 0) { Write-Host "  (log: $log)" }
    return $rc
}
function Find-Card { Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like 'PCI\VEN_1E24&DEV_1533*' } | Select-Object -First 1 }

$card = Find-Card
if (-not $RootPort -and $card) { $RootPort = (Get-PnpDeviceProperty -InstanceId $card.InstanceId -KeyName DEVPKEY_Device_Parent).Data }
if (-not $SkipFlash) {
    if ($card -and $card.Problem -ne 22) { "Disabling $($card.InstanceId)"; & pnputil /disable-device $card.InstanceId | Out-Null }
    $t0 = Get-Date
    "[$(Get-Date -Format HH:mm:ss)] writing both flashes from $rel, verifying and rebooting the FPGA from them ..."
    $p = Join-Path $rel 'otpu_primary.mcs'; $s = Join-Path $rel 'otpu_secondary.mcs'
    if (Run-Ofl 'flash' @('-B', $bridge, '-f', '--verify', '--target-flash', 'both', '--bitstream', $p, '--secondary-bitstream', $s)) {
        throw "flash programming failed: $work\flash.log"
    }
    "[$(Get-Date -Format HH:mm:ss)] flashes written and verified in $([int]((Get-Date) - $t0).TotalMinutes) min"
    if ($card) { & pnputil /remove-device $card.InstanceId | Out-Null }
}
if ($RootPort) { "Restarting the root port $RootPort (the new BARs)"; & pnputil /restart-device $RootPort | Out-Null }
$new = $null
for ($try = 1; $try -le 3 -and -not $new; $try++) {
    if ($try -gt 1) {
        "Windows did not enumerate the card: rebooting the FPGA from flash again (try $try)"
        if (Run-Ofl 'reset' @('-r')) { throw "JTAG reset failed: $work\reset.log" }
        Start-Sleep -Seconds 5
        if ($RootPort) { & pnputil /restart-device $RootPort | Out-Null }
    }
    for ($n = 0; $n -lt 6 -and -not $new; $n++) { & pnputil /scan-devices | Out-Null; Start-Sleep -Seconds 3; $new = Find-Card }
}
if (-not $new) { throw 'the card did not come back: restart Windows fully (Start > Restart), then run the self-test' }
& pnputil /enable-device $new.InstanceId | Out-Null
$sp = (Get-PnpDeviceProperty -InstanceId $new.InstanceId -KeyName DEVPKEY_PciDevice_CurrentLinkSpeed).Data
$wd = (Get-PnpDeviceProperty -InstanceId $new.InstanceId -KeyName DEVPKEY_PciDevice_CurrentLinkWidth).Data
"[$(Get-Date -Format HH:mm:ss)] card back: $($new.InstanceId), PCIe Gen$sp x$wd. (A full restart, not a warm one, trains the most lanes the slot has.)"
