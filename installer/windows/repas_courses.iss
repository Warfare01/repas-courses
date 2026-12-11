; Installeur Windows de Repas et courses.
; Compiler avec Inno Setup 6 :
;   ISCC.exe repas_courses.iss
; La version et le nom du fichier peuvent être passés en ligne de commande :
;   ISCC.exe /DAppVersion=1.0.0 /DOutputName=repas-courses-v1.0-windows-setup repas_courses.iss

#define AppName "Repas et courses"
#define AppExe "repas_courses.exe"
#define SourceDir "..\..\build\windows\x64\runner\Release"

#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif

#ifndef OutputName
  #define OutputName "repas-courses-windows-setup"
#endif

[Setup]
AppId={{8F2B3C41-6E1D-4A5B-9C7E-2D4A6B1F0C33}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Warfare01
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
OutputDir=..\..\dist
OutputBaseFilename={#OutputName}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#AppExe}

[Languages]
Name: "french"; MessagesFile: "compiler:Languages\French.isl"

[Tasks]
Name: "desktopicon"; Description: "Créer un raccourci sur le Bureau"; GroupDescription: "Raccourcis :"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{group}\Désinstaller {#AppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "Lancer {#AppName}"; Flags: nowait postinstall skipifsilent
