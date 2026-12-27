[Setup]
AppId=PocketLens.Desktop
AppName=Pocket Lens
AppVersion=1.1.0
AppPublisher=Pocket Lens
AppPublisherURL=https://github.com/timeturner123/pocket-lens
DefaultDirName={localappdata}\Programs\Pocket Lens
PrivilegesRequired=lowest
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=yes
DisableWelcomePage=yes
DisableFinishedPage=yes
UninstallDisplayIcon={app}\Pocket Lens.exe
SetupIconFile=payload\Phone\PocketLens.ico
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=dist
OutputBaseFilename=PocketLensSetup
Compression=lzma2/fast
SolidCompression=yes
WizardStyle=modern
AppMutex=Local\PocketLensDesktop110
CloseApplications=no
[Files]
Source: "payload\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{userdesktop}\Pocket Lens"; Filename: "{app}\Pocket Lens.exe"; WorkingDir: "{app}"
Name: "{userprograms}\Pocket Lens"; Filename: "{app}\Pocket Lens.exe"; WorkingDir: "{app}"
[Run]
Filename: "{app}\Pocket Lens.exe"; Flags: nowait skipifsilent
[UninstallDelete]
Type: filesandordirs; Name: "{app}\.lens-updates"
[Code]
var OldPhone: String;
function PrepareToInstall(var NeedsRestart: Boolean): String;
var Link, Shell: Variant;
    Shortcut: String;
begin
 Result := '';
 OldPhone := '';
 try
   Shortcut := ExpandConstant('{userprograms}\Pocket Lens.lnk');
   if not FileExists(Shortcut) then Shortcut := ExpandConstant('{userdesktop}\Pocket Lens.lnk');
   if FileExists(Shortcut) then begin
     Shell := CreateOleObject('WScript.Shell');
     Link := Shell.CreateShortcut(Shortcut);
     if FileExists(Link.WorkingDirectory + '\Launch.vbs') then
       OldPhone := Link.WorkingDirectory;
   end;
 except
   Log('No earlier shortcut found.');
 end;
end;
procedure CurStepChanged(CurStep: TSetupStep);
var rc: Integer;
begin
 if CurStep=ssPostInstall then begin
   if not Exec(ExpandConstant('{app}\Runtime\node.exe'), 'migrate.cjs "' + OldPhone + '"', ExpandConstant('{app}'), SW_HIDE, ewWaitUntilTerminated,rc) then
    Log('Could not start migration.');
 end;
end;
