# The SQRL FK33 / FK35's JTAG (its micro-USB port: an FT2232H reporting "SQRL FK"; interface 0 is JTAG, interface 1 a
# serial port) on Windows: Vivado uses it through FTDI's driver, openFPGALoader through WinUSB (installed with Zadig).
#   powershell -ExecutionPolicy Bypass -File jtag_driver.ps1          show which driver each card's JTAG has
#   powershell -ExecutionPolicy Bypass -File jtag_driver.ps1 -Ftdi    (Administrator) back to FTDI's driver, for Vivado:
#       removes the WinUSB driver package Zadig made for it from the driver store and lets Windows pick FTDI's again
param([switch] $Ftdi)
$ErrorActionPreference = 'Stop'

function Get-FkJtag {
    Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like 'USB\VID_0403&PID_6010&MI_00*' } |
        Where-Object { (Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName DEVPKEY_Device_BusReportedDeviceDesc -ErrorAction SilentlyContinue).Data -eq 'SQRL FK' }
}
function Show-FkJtag {
    $all = @(Get-FkJtag)
    if (-not $all) { "No SQRL FK JTAG on USB (connect the card's micro-USB port; the card powered in its slot)."; return }
    foreach ($d in $all) {
        $parent = (Get-PnpDeviceProperty -InstanceId $d.InstanceId -KeyName DEVPKEY_Device_Parent).Data
        $svc = (Get-PnpDeviceProperty -InstanceId $d.InstanceId -KeyName DEVPKEY_Device_Service).Data
        $inf = (Get-PnpDeviceProperty -InstanceId $d.InstanceId -KeyName DEVPKEY_Device_DriverInfPath).Data
        $use = switch ($svc) { 'WinUSB' { 'openFPGALoader' } 'FTDIBUS' { 'Vivado' } default { '?' } }
        "SQRL FK JTAG $($parent.Split('\')[-1]): $svc ($inf) - for $use"
    }
}

if (-not $Ftdi) { Show-FkJtag; return }
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'run this in an Administrator PowerShell' }
$infs = @(Get-FkJtag | ForEach-Object { (Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName DEVPKEY_Device_DriverInfPath).Data } |
          Where-Object { $_ -like 'oem*.inf' } | Sort-Object -Unique)
foreach ($inf in $infs) {
    $prov = (Get-Content (Join-Path $env:windir "INF\$inf") -ErrorAction SilentlyContinue | Select-String -Pattern '^\s*Provider\s*=' | Select-Object -First 1)
    $text = Get-Content (Join-Path $env:windir "INF\$inf") -Raw -ErrorAction SilentlyContinue
    if ($text -match 'winusb' -and $text -match 'VID_0403&PID_6010') {
        "Removing the WinUSB package $inf ($($prov.Line.Trim()))"
        & pnputil /delete-driver $inf /uninstall /force | Out-Null
    } else { "Keeping $inf (not a WinUSB package for the FT2232H)" }
}
& pnputil /scan-devices | Out-Null
Start-Sleep -Seconds 3
Show-FkJtag
