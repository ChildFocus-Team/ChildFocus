; ChildFocus backend installer - compile with Inno Setup 6 (free)
; Run build-backend-bundle.ps1 first so dist\ChildFocus-Backend exists.

#define AppName    "ChildFocus Backend"
#define AppVersion "1.0.0"

[Setup]
AppId={{B7C2D9E4-5F3A-4E7B-9A21-CF0C1D4F0001}
AppName={#AppName}
AppVersion={#AppVersion}
DefaultDirName={autopf}\{#AppName}
DefaultGroupName=ChildFocus
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=ChildFocus-Backend-Setup-x64
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName={#AppName}

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; Flags: unchecked

[Files]
Source: "..\dist\ChildFocus-Backend\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion

[Icons]
Name: "{group}\Start ChildFocus Backend"; Filename: "{app}\start.bat"; WorkingDir: "{app}"
Name: "{group}\Set YouTube API key";      Filename: "{app}\setup-key.bat"; WorkingDir: "{app}"
Name: "{group}\Read me";                  Filename: "{app}\README.txt"
Name: "{autodesktop}\ChildFocus Backend"; Filename: "{app}\start.bat"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\setup-key.bat"; Description: "Enter my YouTube API key now"; Flags: postinstall shellexec skipifsilent

[UninstallDelete]
Type: filesandordirs; Name: "{app}"
