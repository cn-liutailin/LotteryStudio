$ErrorActionPreference = 'Stop'
$csc = Join-Path $env:windir 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$kit = Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Windows Kits\10\UnionMetadata\10.*\Windows.winmd'
$metadata = Get-ChildItem -Path $kit |
    Sort-Object { [version]$_.Directory.Name } -Descending | Select-Object -First 1
if (-not $metadata) { throw 'Install Windows 10/11 SDK (UnionMetadata).' }
$zxing = Join-Path $PSScriptRoot 'zxing.dll'
if ((Get-FileHash -LiteralPath $zxing -Algorithm SHA256).Hash -ne '52F00A43F9574A411009899A6236F3EFB5B597FBAE0F3163DFEC9CBB0C1F4D38') {
    throw 'Expected ZXing.Net 0.16.11 lib/net48/zxing.dll. See NOTICE.txt.'
}
& $csc /nologo /codepage:65001 /target:exe /platform:x64 /optimize+ /r:System.Drawing.dll /r:System.Windows.Forms.dll /r:System.Runtime.dll /r:System.Runtime.InteropServices.WindowsRuntime.dll /r:System.Runtime.WindowsRuntime.dll "/r:$($metadata.FullName)" "/r:$zxing" "/out:$PSScriptRoot\LotteryCamera.exe" "$PSScriptRoot\LotteryCamera.cs"
if ($LASTEXITCODE -ne 0) { throw 'Camera build failed.' }
