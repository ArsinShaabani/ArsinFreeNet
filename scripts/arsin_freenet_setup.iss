#define MyAppName "ArsinFreeNet"
#ifndef MyAppVersion
  #define MyAppVersion "1.5.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\releases\v1.5.0\ArsinFreeNet-Windows"
#endif
#ifndef OutputDir
  #define OutputDir "..\releases\v1.5.0"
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
CloseApplicationsFilter=*.exe,*.dll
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
procedure CloseRunningArsinAndRestoreProxy();
var
  ResultCode: Integer;
  ProxyServer: String;
begin
  // Restore Windows System Proxy if it currently points to ArsinFreeNet loopback
  if RegQueryStringValue(HKEY_CURRENT_USER,
    'Software\Microsoft\Windows\CurrentVersion\Internet Settings',
    'ProxyServer', ProxyServer) then
  begin
    if Pos('127.0.0.1:', ProxyServer) = 1 then
    begin
      RegWriteDWordValue(HKEY_CURRENT_USER,
        'Software\Microsoft\Windows\CurrentVersion\Internet Settings',
        'ProxyEnable', 0);
    end;
  end;

  // Force-close running sing-box core and ArsinFreeNet app so files upgrade cleanly
  Exec('taskkill.exe', '/F /IM sing-box.exe /T', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec('taskkill.exe', '/F /IM arsin_freenet.exe /T', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Sleep(750);
end;

function InitializeSetup(): Boolean;
begin
  CloseRunningArsinAndRestoreProxy();
  Result := True;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  CloseRunningArsinAndRestoreProxy();
  Result := '';
end;
