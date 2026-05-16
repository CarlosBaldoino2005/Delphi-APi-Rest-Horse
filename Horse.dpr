program APIForRequest;

{$APPTYPE CONSOLE}



uses
  System.IOUtils,
  System.SysUtils,
  Winapi.Windows,
  Winapi.WinSock,
  Horse, // Biblioteca principal que cria o servidor HTTP e as rotas da API.
  Horse.CORS, // Permite que outros sistemas/sites chamem esta API sem bloqueio de CORS.
  Horse.Jhonson, // Converte automaticamente objetos JSON para texto JSON na resposta.
  Routes.Test in 'Routes.Test.pas'; // Unit onde ficam as rotas de teste da API.

const
  // Porta e como o "numero da porta" de uma casa: e por ela que o navegador/Postman acessa a API.
  APP_PORT = 9000;

var
  // Esta variavel controla se a finalizacao do servico ja foi gravada no log.
  // Ela evita linhas duplicadas quando o servidor e encerrado por mais de um caminho,
  // por exemplo: ENTER, Ctrl+C ou fechamento da janela do console.
  GServiceFinalized: Boolean = False;

// Monta a lista de URLs de rede que podem ser usadas por outros dispositivos.
//
// Por que esta funcao existe?
// - "localhost" funciona apenas dentro do proprio computador.
// - Para celular ou outro computador acessar a API, eles precisam usar o IP da maquina.
// - Uma maquina pode ter mais de um IP, por isso percorremos todos os enderecos IPv4.
//
// Retorno:
// - Uma string com uma URL por linha, como "API REST rodando em http://192.168.1.239:9000".
// - String vazia quando nenhum IP de rede e encontrado.
function GetMachineAccessUrls: string;
var
  WSAData: TWSAData;
  HostName: array[0..255] of AnsiChar;
  HostInfo: PHostEnt;
  AddressList: MarshaledAStringList;
  Address: PInAddr;
  LIP: string;
begin
  Result := '';

  // Inicializa a biblioteca de sockets do Windows.
  // Sem isso, as funcoes gethostname/gethostbyname podem nao funcionar corretamente.
  if WSAStartup($0202, WSAData) <> 0 then
    Exit;

  try
    // Descobre o nome da maquina na rede.
    // Depois usamos esse nome para pedir ao Windows os IPs associados a ele.
    if gethostname(HostName, SizeOf(HostName)) <> 0 then
      Exit;

    // Busca as informacoes de rede da maquina pelo nome obtido acima.
    HostInfo := gethostbyname(HostName);
    if not Assigned(HostInfo) or not Assigned(HostInfo^.h_addr_list^) then
      Exit;

    // h_addr_list e uma lista de ponteiros para enderecos IP.
    // O while percorre essa lista ate encontrar o item final, que vem nulo.
    AddressList := HostInfo^.h_addr_list;
    while Assigned(AddressList^) do
    begin
      Address := PInAddr(AddressList^);
      LIP := string(inet_ntoa(Address^));

      // Ignora o loopback 127.0.0.1, porque ele so funciona dentro da propria maquina.
      if (LIP <> '') and (LIP <> '127.0.0.1') then
      begin
        if Result <> '' then
          Result := Result + sLineBreak;

        Result := Result + Format('API REST rodando em http://%s:%d', [LIP, APP_PORT]);
      end;

      Inc(AddressList);
    end;
  finally
    // Libera os recursos da biblioteca de sockets inicializada com WSAStartup.
    WSACleanup;
  end;
end;

// Define o caminho completo do arquivo de log do dia.
//
// O arquivo fica na pasta "logs" ao lado do executavel gerado pelo Delphi.
// O nome muda todos os dias no formato: request dd-mm-aaaa.log
// Exemplo: logs\request 16-05-2026.log
function GetLogFilePath: string;
var
  LLogFileName: string;
begin
  LLogFileName := Format('request %s.log', [FormatDateTime('dd-mm-yyyy', Now)]);
  Result := TPath.Combine(TPath.Combine(ExtractFilePath(ParamStr(0)), 'logs'), LLogFileName);
end;

// Escreve uma mensagem tanto no console quanto no arquivo de log.
//
// Esta procedure centraliza o log para evitar repeticao:
// - Writeln mostra em tempo real para quem esta executando a API.
// - TFile.AppendAllText grava a mesma mensagem no arquivo diario.
procedure WriteRequestLog(const AMessage: string);
var
  LLogFilePath: string;
begin
  Writeln(AMessage);

  LLogFilePath := GetLogFilePath;

  // Garante que a pasta "logs" exista antes de tentar gravar o arquivo.
  TDirectory.CreateDirectory(ExtractFilePath(LLogFilePath));
  TFile.AppendAllText(LLogFilePath, AMessage + sLineBreak, TEncoding.UTF8);
end;

// Registra no console e no arquivo de log que o servico foi iniciado.
//
// Esta linha ajuda a saber quando a API subiu, especialmente se ela ficar
// rodando por varias horas ou dias.
procedure LogServiceInitialization;
begin
  WriteRequestLog(Format('[%s] SERVICO INICIADO', [
    FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now)
  ]));
end;

// Mostra e grava os enderecos que podem ser usados para acessar a API.
//
// localhost:
// - Usado no proprio computador onde a API esta rodando.
//
// 0.0.0.0:
// - Significa que o servidor esta ouvindo em todas as interfaces de rede.
//
// IPs da rede:
// - Devem ser usados por celular ou outro computador conectado na mesma rede.
procedure LogServerAccessUrls;
var
  LNetworkUrls: string;
begin
  WriteRequestLog(Format('API REST rodando em http://localhost:%d', [APP_PORT]));
  WriteRequestLog('Servidor ouvindo em todas as interfaces de rede (0.0.0.0).');

  LNetworkUrls := GetMachineAccessUrls;
  if LNetworkUrls = '' then
  begin
    WriteRequestLog('Nenhum IP de rede foi encontrado. Verifique se o computador esta conectado na rede.');
    Exit;
  end;

  WriteRequestLog('Use um dos enderecos abaixo no celular ou em outro computador da mesma rede:');
  WriteRequestLog(LNetworkUrls);
end;

// Registra que o servico foi finalizado.
//
// A variavel GServiceFinalized evita gravar a mesma mensagem duas vezes.
// Isso pode acontecer porque o fechamento pode vir pelo ENTER, pelo Ctrl+C
// ou pelo callback de parada do Horse.
procedure LogServiceFinalization;
begin
  if GServiceFinalized then
    Exit;

  GServiceFinalized := True;
  WriteRequestLog(Format('[%s] SERVICO FINALIZADO', [
    FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now)
  ]));
end;

// Captura eventos de encerramento do console no Windows.
//
// Exemplos de eventos:
// - Ctrl+C
// - Ctrl+Break
// - Fechar a janela do console
// - Encerramento/logoff do Windows
//
// Retorno:
// - False permite que o Windows continue o encerramento normalmente depois do log.
function ConsoleCtrlHandler(ACtrlType: DWORD): BOOL; stdcall;
begin
  case ACtrlType of
    CTRL_C_EVENT,
    CTRL_BREAK_EVENT,
    CTRL_CLOSE_EVENT,
    CTRL_LOGOFF_EVENT,
    CTRL_SHUTDOWN_EVENT:
      LogServiceFinalization;
  end;

  Result := False;
end;

// Monta o caminho completo da requisicao recebida.
//
// ARequest.RawWebRequest.PathInfo contem somente o caminho, por exemplo:
//   /api/v1/soma
//
// ARequest.RawWebRequest.Query contem os parametros depois do "?", por exemplo:
//   a=2&b=3
//
// Resultado final:
//   /api/v1/soma?a=2&b=3
function GetRequestTarget(const ARequest: THorseRequest): string;
var
  LQuery: string;
begin
  Result := ARequest.RawWebRequest.PathInfo;
  LQuery := ARequest.RawWebRequest.Query;

  if LQuery <> '' then
    Result := Result + '?' + LQuery;
end;

// Middleware de log de requisicoes.
//
// Middleware e uma etapa que roda no meio do caminho da requisicao:
// cliente -> middleware -> rota -> resposta.
//
// Esta procedure grava:
// - Data e hora
// - Metodo HTTP, como GET ou POST
// - Caminho acessado
// - IP de quem fez a chamada
//
// ANext e obrigatorio: ele manda a requisicao continuar para a proxima etapa.
// Sem ANext, a rota final nao seria executada.
procedure LogRequests(ARequest: THorseRequest; AResponse: THorseResponse; ANext: TProc);
begin
  WriteRequestLog(Format('[%s] %s %s - IP: %s', [
    FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now),
    ARequest.RawWebRequest.Method,
    GetRequestTarget(ARequest),
    ARequest.RawWebRequest.RemoteAddr
  ]));

  ANext;
end;

begin
  try
    // Ativa o middleware de CORS antes das rotas.
    // Middleware e uma etapa que roda no meio do caminho entre a requisicao e a resposta.
    THorse.Use(CORS);

    // Ativa o middleware JSON.
    // Assim podemos responder usando TJSONObject, e o Horse transforma em JSON para o cliente.
    THorse.Use(Jhonson);

    // Registra em tempo real cada requisicao recebida no console e no arquivo de log.
    THorse.Use(LogRequests);

    // Chama a procedure que registra todas as rotas de teste.
    // Sem esta chamada, as URLs criadas em Routes.Test.pas nao ficam disponiveis.
    RegisterTestRoutes;

    // Registra a funcao que sera chamada quando o console receber eventos
    // como Ctrl+C ou fechamento da janela. Assim conseguimos gravar no log
    // que o servico foi finalizado.
    SetConsoleCtrlHandler(@ConsoleCtrlHandler, True);

    // Host 0.0.0.0 significa "ouvir em todos os IPs da maquina".
    // Isso permite acesso pelo navegador local e tambem por outros dispositivos
    // da mesma rede, desde que o firewall e a rede permitam a conexao.
    THorse.Host := '0.0.0.0';
    THorse.Port := APP_PORT;

    // Inicia o servidor e deixa o programa aguardando requisicoes HTTP.
    // A partir daqui, a API fica "ouvindo" chamadas na porta configurada.
    THorse.Listen(
      procedure
      begin
        // Este primeiro callback roda quando o Horse terminou de iniciar.
        // Por isso, as mensagens de "servico iniciado" ficam aqui:
        // elas so aparecem depois que o servidor realmente esta pronto.
        LogServiceInitialization;
        LogServerAccessUrls;
        Writeln('Pressione ENTER ou Ctrl+C para encerrar.');

        // Mantem a aplicacao console aberta.
        // Quando o usuario pressiona ENTER, pedimos ao Horse para parar.
        Readln;
        THorse.StopListen;
      end,
      procedure
      begin
        // Este segundo callback roda quando o Horse finaliza a escuta.
        // Aqui registramos o encerramento normal do servico.
        LogServiceFinalization;
      end);
  except
    on E: Exception do
      // Se acontecer algum erro inesperado, mostramos o tipo do erro e a mensagem no console.
      Writeln(E.ClassName, ': ', E.Message);
  end;
end.
