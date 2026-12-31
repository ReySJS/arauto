; Instalador. Chamado pelo gerar.py, que passa AppVersion, FileVersion, AppFiles e o nome do produto.ini (Nome, Exe, Pasta).
; Inno Setup 6.3 ou mais novo. Arquivo em UTF-8 com BOM.
#if !Defined(AppVersion) || !Defined(Nome)
  #error Rode pelo gerar.py
#endif

[Setup]
; Nunca mude o AppId, nem se o nome mudar: é por ele que uma versão nova atualiza a antiga.
AppId={{4B6A687D-227C-40AF-8F10-A85E0ACD6A69}
AppName={#Nome}
AppVersion={#AppVersion}
AppVerName={#Nome} {#AppVersion}
VersionInfoVersion={#FileVersion}
WizardStyle=modern
SetupIconFile={#AppFiles}\holograma.ico
UninstallDisplayIcon={app}\{#Exe}.exe
UninstallDisplayName={#Nome}
OutputBaseFilename={#Exe}-{#AppVersion}-instalador
; Só para o usuário atual, sem pedir administrador
PrivilegesRequired=lowest
DefaultDirName={autopf}\{#Exe}
DisableProgramGroupPage=yes
DisableDirPage=yes
MinVersion=10.0
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
; O próprio script fecha o programa aberto (CloseProgram); isto é a segunda rede
CloseApplications=yes
RestartApplications=no
Compression=lzma2
SolidCompression=yes

; A escolha aparece ao abrir, já no idioma do Windows, ou no da instalação anterior. Na atualização pelo programa vem no /LANG
ShowLanguageDialog=yes
LanguageDetectionMethod=uilanguage

; O nome ptbr já está nas instalações feitas até a 0.1.8. O primeiro que servir para o Windows vale; sem nenhum, o en
[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "ptbr"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"
Name: "es"; MessagesFile: "compiler:Languages\Spanish.isl"

; A primeira tela é a de "pronto para instalar" (as de pasta e grupo estão desligadas): ela conta o que o programa faz
[Messages]
ptbr.ReadyLabel2a=A Central é uma sessão do Claude Code com quem você conversa por voz e que cuida das outras: diz o andamento delas, manda recados e abre sessões novas. As instruções dela mandam pedir o seu "sim" antes de publicar, apagar ou arquivar.%n%nDepois de instalar, Win+Alt+C chama a Central.%n%nClique em Instalar para continuar.
ptbr.ReadyLabel2b=A Central é uma sessão do Claude Code com quem você conversa por voz e que cuida das outras: diz o andamento delas, manda recados e abre sessões novas. As instruções dela mandam pedir o seu "sim" antes de publicar, apagar ou arquivar.%n%nDepois de instalar, Win+Alt+C chama a Central.%n%nClique em Instalar para continuar.
en.ReadyLabel2a=The Central is a Claude Code session that you talk to out loud and that looks after the others: it says how they are doing, sends messages and opens new sessions. Its instructions tell it to ask for your "yes" before publishing, deleting or archiving anything.%n%nOnce installed, Win+Alt+C calls the Central.%n%nClick Install to continue.
en.ReadyLabel2b=The Central is a Claude Code session that you talk to out loud and that looks after the others: it says how they are doing, sends messages and opens new sessions. Its instructions tell it to ask for your "yes" before publishing, deleting or archiving anything.%n%nOnce installed, Win+Alt+C calls the Central.%n%nClick Install to continue.
es.ReadyLabel2a=La Central es una sesión de Claude Code con la que conversas por voz y que se ocupa de las demás: dice cómo van, envía mensajes y abre sesiones nuevas. Sus instrucciones le mandan pedir tu «sí» antes de publicar, borrar o archivar.%n%nDespués de instalar, Win+Alt+C llama a la Central.%n%nHaz clic en Instalar para continuar.
es.ReadyLabel2b=La Central es una sesión de Claude Code con la que conversas por voz y que se ocupa de las demás: dice cómo van, envía mensajes y abre sesiones nuevas. Sus instrucciones le mandan pedir tu «sí» antes de publicar, borrar o archivar.%n%nDespués de instalar, Win+Alt+C llama a la Central.%n%nHaz clic en Instalar para continuar.

[CustomMessages]
ptbr.OpenNow=Abrir o {#Nome} agora
en.OpenNow=Open {#Nome} now
es.OpenNow=Abrir {#Nome} ahora
ptbr.StillOpen=O {#Nome} está aberto e não fechou. Feche pelo ícone perto do relógio, em "Sair", e tente de novo.
en.StillOpen={#Nome} is open and didn't close. Close it from the icon near the clock, with "Exit", and try again.
es.StillOpen={#Nome} está abierto y no se cerró. Ciérralo desde el icono junto al reloj, en «Salir», e inténtalo de nuevo.
ptbr.NotKept=Não consegui guardar a versão atual antes de instalar. Confira o espaço em disco.
en.NotKept=I couldn't set the current version aside before installing. Check the free disk space.
es.NotKept=No pude guardar la versión actual antes de instalar. Revisa el espacio en disco.
ptbr.EraseToo=Apagar também a sua configuração (nome, instruções da Central, link, idioma, cores e aparência do holograma)?%n%nEm "Não", ela fica guardada para quando você instalar de novo.
en.EraseToo=Delete your settings too (name, Central instructions, link, language, colors and hologram appearance)?%n%nWith "No", they are kept for when you install again.
es.EraseToo=¿Borrar también tu configuración (nombre, instrucciones de la Central, enlace, idioma, colores y apariencia del holograma)?%n%nCon «No», queda guardada para cuando vuelvas a instalar.

[Files]
Source: "{#AppFiles}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

; Sem atalho de inicialização: iniciar com o Windows é uma opção do programa, desligada por padrão
[Icons]
Name: "{autoprograms}\{#Nome}"; Filename: "{app}\{#Exe}.exe"; WorkingDir: "{app}"

[Run]
Filename: "{app}\{#Exe}.exe"; Description: "{cm:OpenNow}"; Flags: nowait postinstall skipifsilent
; Atualização pedida no próprio programa (atualizar.ahk): instala sem perguntas e o abre de novo
Filename: "{app}\{#Exe}.exe"; Flags: nowait; Check: Updating

[Code]
const
  WM_CLOSE = $0010;
  RunKey = 'Software\Microsoft\Windows\CurrentVersion\Run';

var
  Installed, Kept: Boolean;

function Updating(): Boolean;
begin
  Result := ExpandConstant('{param:REABRIR|0}') = '1';
end;

{ Copies the files of a folder and of the ones inside it. }
function CopyFolder(FromDir, ToDir: String): Boolean;
var
  Found: TFindRec;
begin
  Result := ForceDirectories(ToDir);
  if Result and FindFirst(FromDir + '\*', Found) then
  try
    repeat
      if (Found.Attributes and FILE_ATTRIBUTE_DIRECTORY) = 0 then
        Result := CopyFile(FromDir + '\' + Found.Name, ToDir + '\' + Found.Name, False) and Result
      else if (Found.Name <> '.') and (Found.Name <> '..') then
        Result := CopyFolder(FromDir + '\' + Found.Name, ToDir + '\' + Found.Name) and Result;
    until not FindNext(Found);
  finally
    FindClose(Found);
  end;
end;

function DataFolder(): String;
begin
  Result := ExpandConstant('{localappdata}\{#Pasta}');
end;

{ The hidden main window of each program is titled with its own full path. Closing it runs the normal exit. }
function CloseWindow(Path: String): Boolean;
var
  Wnd: HWND;
  Tries: Integer;
begin
  Tries := 0;
  Wnd := FindWindowByWindowName(Path);
  if Wnd <> 0 then
  begin
    Log('Fechando ' + Path);
    PostMessage(Wnd, WM_CLOSE, 0, 0);
    while (Wnd <> 0) and (Tries < 200) do
    begin
      Sleep(100);
      Tries := Tries + 1;
      Wnd := FindWindowByWindowName(Path);
    end;
    { WebView2 processes take a moment to release their files }
    Sleep(1500);
  end;
  Result := Wnd = 0;
end;

function CloseProgram(): Boolean;
var
  Helper: Boolean;
begin
  Helper := CloseWindow(ExpandConstant('{app}\{#Exe}-auxiliar.exe'));
  Result := CloseWindow(ExpandConstant('{app}\{#Exe}.exe')) and Helper;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  if not CloseProgram() then
    Result := CustomMessage('StillOpen')
  else if Updating() and FileExists(ExpandConstant('{app}\{#Exe}.exe')) then
  begin
    Kept := CopyFolder(ExpandConstant('{app}'), ExpandConstant('{tmp}\antes'));
    if not Kept then
      Result := CustomMessage('NotKept');
  end;
end;

{ A new installation starts in the language chosen here. Whoever already has settings keeps the language they use (idioma.ahk). }
procedure KeepLanguage();
var
  Chosen: String;
begin
  if FileExists(DataFolder() + '\config.ini') or FileExists(DataFolder() + '\idioma.ini') then
    Exit;
  Chosen := ActiveLanguage();
  if Chosen = 'ptbr' then
    Chosen := 'pt';
  if not ForceDirectories(DataFolder()) or not SaveStringToFile(DataFolder() + '\idioma.ini', 'Idioma = ' + Chosen + #13#10, False) then
    Log('O idioma escolhido não ficou gravado');
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    Installed := True;
    KeepLanguage();
  end;
end;

{ An update that did not finish puts the previous files back and opens the program again, if it was closed. The program tells the
  person (UpdateResume). Before the first page there is no app folder yet, and nothing was closed either. }
procedure DeinitializeSetup();
var
  Path: String;
  Code: Integer;
begin
  if Installed or not Updating() then
    Exit;
  try
    Path := ExpandConstant('{app}\{#Exe}.exe');
  except
    Exit;
  end;
  if Kept and not CopyFolder(ExpandConstant('{tmp}\antes'), ExpandConstant('{app}')) then
    Log('Nem todos os arquivos anteriores voltaram');
  if FileExists(Path) and (FindWindowByWindowName(Path) = 0) then
    Exec(Path, '', ExtractFileDir(Path), SW_SHOWNORMAL, ewNoWait, Code);
end;

{ Drawing cache and logs always go. The person's settings only go if they say so; silent mode keeps them. }
procedure CleanData();
begin
  RegDeleteValue(HKCU, RunKey, '{#Exe}');
  DelTree(DataFolder() + '\WebView2', True, True, True);
  DelTree(DataFolder() + '\atualizacao', True, True, True);
  DeleteFile(DataFolder() + '\atualizacao.ini');
  DeleteFile(DataFolder() + '\registro.log');
  DeleteFile(DataFolder() + '\auxiliar.log');
  DeleteFile(DataFolder() + '\nomes-da-interface.txt');
  DeleteFile(DataFolder() + '\ultimo-passo.ini');
  if not FileExists(DataFolder() + '\config.ini') then   { never set up: nothing of the person's to keep }
    DeleteFile(DataFolder() + '\idioma.ini');
  if DirExists(DataFolder()) and not UninstallSilent() then
    if MsgBox(CustomMessage('EraseToo'), mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
      DelTree(DataFolder(), True, True, True);
  RemoveDir(DataFolder());   { only if empty }
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
  begin
    CloseProgram();
    CleanData();
  end;
end;
