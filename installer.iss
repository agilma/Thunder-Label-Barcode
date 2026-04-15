#define MyAppVersion "1.0.2"

[Setup]
AppName=Balimurni Barcode
AppVersion={#MyAppVersion}
AppPublisher=PT Thunder Labs Indonesia
AppPublisherURL=https://thunderlab.id
AppComments=Balimurni Barcode
DefaultDirName={localappdata}\BalimurniBarcode
DefaultGroupName=Balimurni
OutputDir=.
OutputBaseFilename=installer_balimurni_barcode_{#MyAppVersion}
Compression=lzma
SolidCompression=yes
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
UninstallDisplayIcon={app}\app_icon.ico

[Files]
Source: "build\windows\x64\runner\Release\barcode_printer.exe"; DestDir: "{app}"; DestName: "balimurni_barcode.exe"; Flags: ignoreversion
Source: "build\windows\x64\runner\Release\flutter_windows.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\windows\x64\runner\Release\pdfium.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\windows\x64\runner\Release\printing_plugin.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "app_icon.ico"; DestDir: "{app}"; Flags: ignoreversion
Source: "build\windows\x64\runner\Release\data\*"; DestDir: "{app}\data"; Flags: recursesubdirs createallsubdirs ignoreversion

[Icons]
Name: "{userdesktop}\Balimurni Barcode"; Filename: "{app}\balimurni_barcode.exe"
Name: "{group}\Balimurni Barcode"; Filename: "{app}\balimurni_barcode.exe"

[Run]
Filename: "{app}\balimurni_barcode.exe"; Description: "Jalankan Balimurni Barcode"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
Type: files; Name: "{app}\log.txt"
Type: filesandordirs; Name: "{app}\data"
Type: dirifempty; Name: "{app}"
