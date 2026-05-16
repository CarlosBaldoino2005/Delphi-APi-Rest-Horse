unit Routes.Test;

interface

procedure RegisterTestRoutes;

implementation

uses
  System.DateUtils,
  System.JSON,
  System.SysUtils,
  Horse;

const
  // Centralizar as URLs evita "texto magico" espalhado pelo codigo.
  // Se a rota mudar um dia, alteramos aqui em um unico lugar.
  ROUTE_HOME = '/';
  ROUTE_PING = '/ping';
  ROUTE_TEST = '/api/v1/teste';
  ROUTE_SUM = '/api/v1/soma';
  ROUTE_MULTIPLY = '/api/v1/multiplicar/:a/:b';

  // Texto mostrado na rota inicial para ajudar quem esta testando a API.
  AVAILABLE_ROUTES =
    'GET /ping | GET /api/v1/teste | POST /api/v1/teste | ' +
    'GET /api/v1/soma?a=2&b=3 | GET /api/v1/multiplicar/:a/:b';

// Envia uma resposta de erro em formato JSON.
// AResponse e o objeto usado para responder ao cliente.
// AStatus e o codigo HTTP, por exemplo 400 para "requisicao invalida".
// AMessage e o texto explicando o erro para quem chamou a API.
procedure SendJSONError(const AResponse: THorseResponse; const AStatus: Integer;
  const AMessage: string);
var
  LJSON: TJSONObject;
begin
  // Cria um objeto JSON vazio. Ele sera preenchido com os campos da resposta.
  LJSON := TJSONObject.Create;

  // Adiciona o campo "error" com a mensagem recebida pela procedure.
  LJSON.AddPair('error', AMessage);

  // Define o status HTTP e envia o JSON para o cliente.
  AResponse.Status(AStatus).Send<TJSONObject>(LJSON);
end;

// Cria um JSON simples com uma mensagem e a data/hora do servidor.
// Esta funcao evita repetir o mesmo codigo em rotas simples.
function CreateMessageJSON(const AMessage, AMethod: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('message', AMessage);
  Result.AddPair('method', AMethod);
  Result.AddPair('serverTime', DateToISO8601(Now, False));
end;

// Tenta ler um numero decimal que veio na query string da URL.
// Query string e a parte depois do ponto de interrogacao, como ?a=2&b=3.
// Se conseguir converter para Double, retorna True e coloca o numero em AValue.
// Se nao conseguir, retorna False.
function TryGetFloatQuery(const ARequest: THorseRequest; const AName: string;
  out AValue: Double): Boolean;
var
  LRawValue: string;
begin
  // Pega o valor bruto recebido na URL. Exemplo: em ?a=2, AName = 'a' retorna '2'.
  LRawValue := ARequest.Query[AName];

  // Tenta transformar o texto em numero.
  // TFormatSettings.Invariant evita problemas com virgula/ponto em numeros decimais.
  Result := TryStrToFloat(LRawValue, AValue, TFormatSettings.Invariant);
end;

// Tenta ler um numero decimal que veio como parametro da rota.
// Parametro da rota e uma parte da URL, como /multiplicar/2/3.
// No Horse, os nomes sao definidos na rota com :a e :b.
function TryGetFloatParam(const ARequest: THorseRequest; const AName: string;
  out AValue: Double): Boolean;
var
  LRawValue: string;
begin
  // Pega o valor bruto da rota. Exemplo: /multiplicar/2/3 com AName = 'a' retorna '2'.
  LRawValue := ARequest.Params[AName];

  // Tenta converter o texto recebido para numero decimal.
  Result := TryStrToFloat(LRawValue, AValue, TFormatSettings.Invariant);
end;

// Handler da rota inicial.
// Handler e a procedure que executa quando uma rota e chamada.
procedure HandleHome(ARequest: THorseRequest; AResponse: THorseResponse);
var
  LJSON: TJSONObject;
begin
  // ARequest nao e usado aqui porque esta rota sempre devolve a mesma informacao.

  LJSON := TJSONObject.Create;
  LJSON.AddPair('name', 'API For Request');
  LJSON.AddPair('status', 'online');
  LJSON.AddPair('routes', AVAILABLE_ROUTES);

  AResponse.Send<TJSONObject>(LJSON);
end;

// Handler da rota /ping.
// Serve para verificar rapidamente se a API esta respondendo.
procedure HandlePing(ARequest: THorseRequest; AResponse: THorseResponse);
begin
  AResponse.Send<TJSONObject>(CreateMessageJSON('pong', 'GET'));
end;

// Handler do GET /api/v1/teste.
// GET normalmente e usado quando queremos apenas consultar alguma informacao.
procedure HandleGetTest(ARequest: THorseRequest; AResponse: THorseResponse);
begin
  AResponse.Send<TJSONObject>(
    CreateMessageJSON('Rota de teste funcionando', 'GET'));
end;

// Handler da rota de soma.
// Exemplo de chamada: GET /api/v1/soma?a=2&b=3
procedure HandleSum(ARequest: THorseRequest; AResponse: THorseResponse);
var
  LA: Double;
  LB: Double;
  LJSON: TJSONObject;
begin
  // Primeiro validamos a entrada. Se os dados estiverem errados, paramos aqui.
  if (not TryGetFloatQuery(ARequest, 'a', LA)) or
    (not TryGetFloatQuery(ARequest, 'b', LB)) then
  begin
    SendJSONError(AResponse, 400,
      'Informe os parametros numericos "a" e "b". Exemplo: /api/v1/soma?a=2&b=3');
    Exit;
  end;

  // Depois montamos a resposta somente com a regra desta rota: somar.
  LJSON := TJSONObject.Create;
  LJSON.AddPair('operation', 'soma');
  LJSON.AddPair('a', TJSONNumber.Create(LA));
  LJSON.AddPair('b', TJSONNumber.Create(LB));
  LJSON.AddPair('result', TJSONNumber.Create(LA + LB));

  AResponse.Send<TJSONObject>(LJSON);
end;

// Handler da rota de multiplicacao.
// Exemplo de chamada: GET /api/v1/multiplicar/2/3
procedure HandleMultiply(ARequest: THorseRequest; AResponse: THorseResponse);
var
  LA: Double;
  LB: Double;
  LJSON: TJSONObject;
begin
  // Nesta rota os numeros ficam no caminho da URL, nao depois do ponto de interrogacao.
  if (not TryGetFloatParam(ARequest, 'a', LA)) or
    (not TryGetFloatParam(ARequest, 'b', LB)) then
  begin
    SendJSONError(AResponse, 400,
      'Informe valores numericos na rota. Exemplo: /api/v1/multiplicar/2/3');
    Exit;
  end;

  LJSON := TJSONObject.Create;
  LJSON.AddPair('operation', 'multiplicar');
  LJSON.AddPair('a', TJSONNumber.Create(LA));
  LJSON.AddPair('b', TJSONNumber.Create(LB));
  LJSON.AddPair('result', TJSONNumber.Create(LA * LB));

  AResponse.Send<TJSONObject>(LJSON);
end;

// Handler do POST /api/v1/teste.
// POST normalmente e usado quando o cliente envia dados no corpo da requisicao.
procedure HandlePostTest(ARequest: THorseRequest; AResponse: THorseResponse);
var
  LBody: TJSONObject;
  LJSON: TJSONObject;
begin
  // O middleware Jhonson tenta converter o corpo da requisicao para JSON.
  // Aqui pegamos esse JSON ja convertido.
  try
    LBody := ARequest.Body<TJSONObject>;
  except
    SendJSONError(AResponse, 400, 'Envie um JSON valido no corpo da requisicao.');
    Exit;
  end;

  if not Assigned(LBody) then
  begin
    SendJSONError(AResponse, 400, 'Envie um JSON no corpo da requisicao.');
    Exit;
  end;

  LJSON := TJSONObject.Create;
  LJSON.AddPair('method', 'POST');
  LJSON.AddPair('receivedAt', DateToISO8601(Now, False));

  // Clone cria uma copia do JSON recebido para colocar na resposta.
  LJSON.AddPair('body', LBody.Clone as TJSONValue);

  AResponse.Send<TJSONObject>(LJSON);
end;

// Registra todas as rotas de teste da API.
// Agora esta procedure fica enxuta: ela apenas liga cada URL ao seu handler.
procedure RegisterTestRoutes;
begin
  THorse.Get(ROUTE_HOME, HandleHome);
  THorse.Get(ROUTE_PING, HandlePing);
  THorse.Get(ROUTE_TEST, HandleGetTest);
  THorse.Get(ROUTE_SUM, HandleSum);
  THorse.Get(ROUTE_MULTIPLY, HandleMultiply);
  THorse.Post(ROUTE_TEST, HandlePostTest);
end;

end.
