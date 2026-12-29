; Só para o teste do workflow: imita o Holograma de teste (mesmo AppId), que apaga a própria pasta ao sair.
; Serve para provar que o instalador copia as escolhas antes de removê-lo.
[Setup]
AppId={{CC59ABE0-BF57-4150-AD2C-FD739EDB5E80}
AppName=Holograma
AppVersion=0.0.3
OutputBaseFilename=holograma-de-teste
PrivilegesRequired=lowest
DefaultDirName={autopf}\Holograma
DisableDirPage=yes
DisableProgramGroupPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Files]
Source: "holograma-de-teste.iss"; DestDir: "{app}"

[UninstallDelete]
Type: filesandordirs; Name: "{localappdata}\Holograma"
