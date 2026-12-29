; Instalador. Chamado pelo gerar.py, que passa AppVersion, AppFiles e o nome do produto.ini (Nome, Exe, Pasta).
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
VersionInfoVersion={#AppVersion}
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

[Languages]
Name: "ptbr"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Files]
Source: "{#AppFiles}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

; Sem atalho de inicialização: iniciar com o Windows é uma opção do programa, desligada por padrão
[Icons]
Name: "{autoprograms}\{#Nome}"; Filename: "{app}\{#Exe}.exe"; WorkingDir: "{app}"

[Run]
Filename: "{app}\{#Exe}.exe"; Description: "Abrir o {#Nome} agora"; Flags: nowait postinstall skipifsilent

[Code]
const
  WM_CLOSE = $0010;
  TestHologram = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{CC59ABE0-BF57-4150-AD2C-FD739EDB5E80}_is1';
  RunKey = 'Software\Microsoft\Windows\CurrentVersion\Run';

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
    while (Wnd <> 0) and (Tries < 50) do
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
    Result := 'O {#Nome} está aberto e não fechou. Feche pelo ícone perto do relógio, em "Sair", e tente de novo.';
end;

{ The Holograma of the tests erases its own folder when removed, so its choices are copied first.
  Existing choices are never replaced. True when there is nothing left to lose. }
function KeepHologramChoices(): Boolean;
var
  Old, New: String;
begin
  Old := ExpandConstant('{localappdata}\Holograma\holograma.ini');
  New := DataFolder() + '\holograma.ini';
  Result := (not FileExists(Old)) or FileExists(New);
  if not Result then
  begin
    ForceDirectories(DataFolder());
    Result := FileCopy(Old, New, True);
    if Result then Log('Escolhas do holograma copiadas') else Log('Escolhas do holograma não copiadas');
  end;
end;

procedure ReplaceTestHologram();
var
  Command: String;
  Code: Integer;
begin
  if not KeepHologramChoices() then
    exit;
  if not RegQueryStringValue(HKCU, TestHologram, 'UninstallString', Command) then
    exit;
  if not WizardSilent() then
    if MsgBox('O Holograma de teste ainda está instalado. O {#Nome} já traz o holograma, com as suas escolhas de cor e forma.' + #13#10#13#10
        + 'Remover o Holograma de teste?', mbConfirmation, MB_YESNO) <> IDYES then
      exit;
  if Exec(RemoveQuotes(Command), '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART', '', SW_HIDE, ewWaitUntilTerminated, Code) then
    Log('Holograma de teste removido, código ' + IntToStr(Code))
  else
    Log('Holograma de teste não removido: ' + SysErrorMessage(Code));
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
    ReplaceTestHologram();
end;

{ Drawing cache and logs always go. The person's settings only go if they say so; silent mode keeps them. }
procedure CleanData();
begin
  RegDeleteValue(HKCU, RunKey, '{#Exe}');
  DelTree(DataFolder() + '\WebView2', True, True, True);
  DeleteFile(DataFolder() + '\registro.log');
  DeleteFile(DataFolder() + '\auxiliar.log');
  DeleteFile(DataFolder() + '\nomes-da-interface.txt');
  DeleteFile(DataFolder() + '\ultimo-passo.ini');
  if DirExists(DataFolder()) and not UninstallSilent() then
    if MsgBox('Apagar também a sua configuração (nome, instruções da Central, link e aparência do holograma)?' + #13#10#13#10
        + 'Em "Não", ela fica guardada para quando você instalar de novo.', mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then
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
