; 先构建 Windows x64 Release，再用 Inno Setup 7 编译此文件。
#define Bundle SourcePath + "..\..\build\windows\x64\runner\Release"
#define Binary Bundle + "\fbooks.exe"
#define Version GetStringFileInfo(Binary, "ProductVersion")
#ifndef Revision
  #define Revision "1"
#endif
#if Version == "" || !FileExists(Bundle + "\data\app.so") || !FileExists(Bundle + "\flutter_windows.dll")
  #error Missing Windows Release bundle
#endif

[Setup]
AppId=com.github.vonhezhou.fbooks
AppName=Fbooks
AppVersion={#Version}-{#Revision}
VersionInfoVersion={#GetVersionNumbersString(Binary)}
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
DefaultDirName={localappdata}\Programs\Fbooks
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\fbooks.exe
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
OutputDir=..\..\build\windows\installer
OutputBaseFilename=Fbooks-{#Version}-{#Revision}-windows-x64
ChangesAssociations=yes
CloseApplications=no
Compression=lzma2
SolidCompression=yes

[Files]
Source: "{#Binary}"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Bundle}\*.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Bundle}\native_assets.json"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#Bundle}\data\*"; DestDir: "{app}\data"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{userprograms}\Fbooks"; Filename: "{app}\fbooks.exe"; WorkingDir: "{app}"

[Registry]
; 只添加候选，不设置扩展名默认值或 UserChoice，也不接管通用 ZIP 和网页。
#define ProgId "com.github.vonhezhou.fbooks.Document"
Root: HKCU; Subkey: "Software\Classes\{#ProgId}"; ValueType: string; ValueData: "Fbooks"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\{#ProgId}\DefaultIcon"; ValueType: string; ValueData: """{app}\fbooks.exe"",0"
Root: HKCU; Subkey: "Software\Classes\{#ProgId}\shell\open\command"; ValueType: string; ValueData: """{app}\fbooks.exe"" -- ""%1"""
#dim Extensions[11] {"epub", "cbz", "pdf", "txt", "mobi", "azw3", "fb2", "fbz", "mp3", "m4a", "m4b"}
#define Index
#sub RegisterExtension
Root: HKCU; Subkey: "Software\Classes\.{#Extensions[Index]}\OpenWithProgids"; ValueType: string; ValueName: "{#ProgId}"; ValueData: ""; Flags: uninsdeletevalue uninsdeletekeyifempty
#endsub
#for {Index = 0; Index < DimOf(Extensions); Index++} RegisterExtension
