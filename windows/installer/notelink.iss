; Installer for Windows. Build the app first, then:
;   iscc /DAppVersion=1.2.0 windows\installer\notelink.iss
#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif

[Setup]
; Never change AppId: it is how Windows knows an update from another program.
AppId={{B7C1D7B4-5A0E-4B0B-9C0D-6A6B3B7E2F41}
AppName=NoteLink
AppVersion={#AppVersion}
AppPublisher=DannStone
DefaultDirName={autopf}\NoteLink
DefaultGroupName=NoteLink
DisableProgramGroupPage=yes
; Installs for the current user, without asking for an administrator.
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputDir=..\..\build\installer
OutputBaseFilename=NoteLink-{#AppVersion}-windows
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\NoteLink.exe
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Languages]
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{group}\NoteLink"; Filename: "{app}\NoteLink.exe"
Name: "{autodesktop}\NoteLink"; Filename: "{app}\NoteLink.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\NoteLink.exe"; Description: "{cm:LaunchProgram,NoteLink}"; Flags: nowait postinstall skipifsilent
; The app updates itself with /SILENT /RELAUNCH=1 (lib/services/updates.dart).
Filename: "{app}\NoteLink.exe"; Flags: nowait skipifnotsilent; Check: Relaunch

[Code]
function Relaunch: Boolean;
begin
  Result := ExpandConstant('{param:relaunch|0}') = '1';
end;
