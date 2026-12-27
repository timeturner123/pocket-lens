$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$true
Expand-Archive source.zip payload
New-Item -Type Directory dist,payload\Runtime,payload\Desktop | Out-Null
Copy-Item migrate.cjs payload
Copy-Item (Get-Command node.exe).Source payload\Runtime\node.exe
Invoke-WebRequest "https://raw.githubusercontent.com/nodejs/node/$(node -v)/LICENSE" -OutFile payload\Runtime\LICENSE.txt
npm.cmd install --ignore-scripts --no-audit --no-fund --save-exact electron@45.8.2
& .\node_modules\.bin\install-electron.cmd
Move-Item node_modules\electron\dist payload\Desktop\Engine
Set-Content payload\Desktop\package.json '{"name":"pocket-lens","version":"1.1.0","main":"main.js","private":true}' -Encoding ascii
Set-Content payload\Desktop\main.js 'require(process.env.LENS_ENTRY)' -Encoding ascii
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /win32icon:payload\Phone\PocketLens.ico '/out:payload\Pocket Lens.exe' Launcher.cs
node payload/updater.cjs package payload/Phone dist/Pocket-Lens-update.json
if ((Get-FileHash dist/Pocket-Lens-update.json).Hash -ne (Get-Content update.sha256 -Raw).Trim()) {throw 'Unexpected updater file'}
$compile = "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe"
& $compile /Qp setup.iss
$setup=Resolve-Path dist\PocketLensSetup.exe
$app="$env:LOCALAPPDATA\Programs\Pocket Lens"
function Run-SetupTest($exe){
 $proc=Start-Process $exe -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -Wait -PassThru
 if($proc.ExitCode){throw "Setup exited $($proc.ExitCode)"}
}
Run-SetupTest $setup
$startMenu=Join-Path ([Environment]::GetFolderPath('Programs')) 'Pocket Lens.lnk'
$desktop=Join-Path ([Environment]::GetFolderPath('Desktop')) 'Pocket Lens.lnk'
foreach ($item in @($startMenu,$desktop,"$app\Desktop\Engine\electron.exe","$app\Runtime\node.exe","$app\Pocket Lens.exe","$app\unins000.exe")){
 if(!(Test-Path $item)){throw "Missing $item"}
}
Write-Host 'PASS bundled runtime, installed files and both shortcuts'
$proc=Start-Process "$app\Pocket Lens.exe" -PassThru
$ok=$false
for($i=0;$i -lt 60;$i++){
 Start-Sleep 1
 if($proc.HasExited){break}
 $visiblePhone=Get-Process electron -ErrorAction SilentlyContinue | Where-Object MainWindowTitle -like '*Lens-*'
 if($visiblePhone){
  $state=Invoke-RestMethod 'http://127.0.0.1:41763/updates/status' -Headers @{'sec-fetch-site'='same-origin';'x-lens-update'='1'}
  if($state.version -eq '1.1.0'){ $ok=$true; break }
 }
}
if(!$ok){
 Get-Process | Where-Object ProcessName -in @('Pocket Lens','node','powershell','electron') | Select-Object ProcessName,MainWindowTitle
 throw 'Phone launch test failed'
}
Write-Host 'PASS Windows desktop launch, version 1.1.0 and local service'
New-Item -ItemType File "$app\.lens-updates\restart" -Force | Out-Null
if(!$proc.WaitForExit(20000)){throw 'Launcher did not exit'}
Start-Sleep 2
Run-SetupTest "$app\unins000.exe"
if((Test-Path $startMenu) -or (Test-Path $desktop) -or (Test-Path "$app\Pocket Lens.exe")){throw 'Uninstall failed'}
Write-Host 'PASS Windows uninstall'
Copy-Item notes.md dist
Set-Location dist
Get-FileHash PocketLensSetup.exe,Pocket-Lens-update.json | ForEach-Object { $_.Hash.ToLower()+'  '+(Split-Path $_.Path -Leaf) } | Set-Content -Encoding ascii SHA256SUMS.txt
[IO.File]::WriteAllText((Resolve-Path SHA256SUMS.txt).Path,((Get-Content SHA256SUMS.txt) -join "`n")+"`n")
Get-Content SHA256SUMS.txt
