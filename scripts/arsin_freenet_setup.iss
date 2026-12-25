#define MyAppName "ArsinFreeNet"
#ifndef MyAppVersion
  #define MyAppVersion "1.4.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\releases\v1.2.0\ArsinFreeNet-Windows"
#endif
#ifndef OutputDir
  #define OutputDir "..\releases\v1.2.0"
#endif

[Setup]
AppId={{8F9B3A1D-4C2E-4A7B-9F1E-3B6D8A2C5E01}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher=ArsinFreeNet Open Source
AppPublisherURL=https://github.com/ArsinShaabani/ArsinFreeNet
AppSupportURL=https://github.com/ArsinShaabani/ArsinFreeNet/issues
AppUpdatesURL=https://github.com/ArsinShaabani/ArsinFreeNet/releases
DefaultDirName={localappdata}\{#MyAppName}
DefaultGroupName={#MyAppName}
PrivilegesRequired=lowest
DisableProgramGroupPage=yes
OutputDir={#OutputDir}
OutputBaseFilename=ArsinFreeNet-Setup-windows-x64
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\arsin_freenet.exe
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=force
RestartApplications=no
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#MyAppName}"; Filename: "{app}\arsin_freenet.exe"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\arsin_freenet.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\arsin_freenet.exe"; Description: "Launch {#MyAppName}"; Flags: nowait postinstall skipifsilent
Filename: "{app}\arsin_freenet.exe"; Flags: nowait runasoriginaluser; Check: WizardSilent

[Code]
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ResultCode: Integer;
begin
  Exec('taskkill.exe', '/F /IM sing-box.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec('taskkill.exe', '/F /IM arsin_freenet.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Sleep(500);
  Result := '';
end;
