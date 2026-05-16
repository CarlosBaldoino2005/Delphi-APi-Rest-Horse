program APIForRequest;

{$APPTYPE CONSOLE}



uses
  System.SysUtils,
  Horse, // Biblioteca principal que cria o servidor HTTP e as rotas da API.
  Horse.CORS, // Permite que outros sistemas/sites chamem esta API sem bloqueio de CORS.
  Horse.Jhonson, // Converte automaticamente objetos JSON para texto JSON na resposta.
  Routes.Test in 'Routes.Test.pas'; // Unit onde ficam as rotas de teste da API.

const
  // Porta e como o "numero da porta" de uma casa: e por ela que o navegador/Postman acessa a API.
  APP_PORT = 9000;

begin
  try
    // Ativa o middleware de CORS antes das rotas.
    // Middleware e uma etapa que roda no meio do caminho entre a requisicao e a resposta.
    THorse.Use(CORS);

    // Ativa o middleware JSON.
    // Assim podemos responder usando TJSONObject, e o Horse transforma em JSON para o cliente.
    THorse.Use(Jhonson);

    // Chama a procedure que registra todas as rotas de teste.
    // Sem esta chamada, as URLs criadas em Routes.Test.pas nao ficam disponiveis.
    RegisterTestRoutes;

    // Mostra no console em qual endereco a API esta rodando.
    Writeln(Format('API REST rodando em http://localhost:%d', [APP_PORT]));
    Writeln('Pressione Ctrl+C para encerrar.');

    // Inicia o servidor e deixa o programa aguardando requisicoes HTTP.
    // A partir daqui, a API fica "ouvindo" chamadas na porta configurada.
    THorse.Listen(APP_PORT);
  except
    on E: Exception do
      // Se acontecer algum erro inesperado, mostramos o tipo do erro e a mensagem no console.
      Writeln(E.ClassName, ': ', E.Message);
  end;
end.
