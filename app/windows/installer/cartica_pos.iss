; Instalador de Cartica POS para Windows (spec 009). Lo compila el flujo
; app-release.yml con Inno Setup:
;   iscc /DAppVersion=0.4.0 app\windows\installer\cartica_pos.iss
; Se instala por usuario, sin pedir administrador, para que la caja se
; actualice sola. Los datos viven en la carpeta del usuario y no se tocan al
; actualizar ni al desinstalar (RF-009-05).

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif

[Setup]
AppId={{6F1B6C1E-3C3A-4D7B-9B3E-5A7C2C0F9A41}
AppName=Cartica POS
AppVersion={#AppVersion}
AppPublisher=Cartica
DefaultDirName={localappdata}\Programs\Cartica POS
DefaultGroupName=Cartica POS
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=..\..\build\installer
OutputBaseFilename=cartica-pos-{#AppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no
UninstallDisplayIcon={app}\cartica_pos.exe

[Languages]
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "Crear un acceso en el escritorio"; GroupDescription: "Accesos:"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Cartica POS"; Filename: "{app}\cartica_pos.exe"
Name: "{autodesktop}\Cartica POS"; Filename: "{app}\cartica_pos.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\cartica_pos.exe"; Description: "Abrir Cartica POS"; Flags: nowait postinstall
