# Delphi API REST com Horse

API REST de exemplo criada em Delphi usando [Horse](https://github.com/HashLoad/horse), [Boss](https://github.com/HashLoad/boss), Jhonson para JSON e middleware de CORS.

O projeto foi organizado para estudo: as rotas ficam separadas em handlers, com comentarios didaticos explicando o fluxo de uma requisicao HTTP.

## Tecnologias

- Delphi
- Horse
- Boss
- Horse CORS
- Jhonson

## Como Executar

1. Instale as dependencias com Boss:

```bash
boss install
```

2. Abra `Horse.dproj` no Delphi.

3. Compile e execute o projeto.

4. A API ficara disponivel em:

```text
http://localhost:9000
```

## Rotas Disponiveis

### Status da API

```http
GET /
```

Retorna nome, status e lista de rotas.

### Health Check

```http
GET /ping
```

Retorna uma resposta simples para validar se a API esta online.

### Teste GET

```http
GET /api/v1/teste
```

Retorna uma mensagem confirmando que a rota esta funcionando.

### Teste POST

```http
POST /api/v1/teste
Content-Type: application/json

{
  "nome": "Carlos",
  "mensagem": "Teste da API"
}
```

Retorna o JSON enviado no corpo da requisicao.

### Soma

```http
GET /api/v1/soma?a=2&b=3
```

Retorna a soma dos parametros `a` e `b`.

### Multiplicacao

```http
GET /api/v1/multiplicar/2/3
```

Retorna a multiplicacao dos valores enviados na URL.

## Estrutura Principal

```text
.
├── Horse.dpr          # Inicializacao da API
├── Horse.dproj        # Projeto Delphi
├── Routes.Test.pas    # Rotas e handlers de teste
├── boss.json          # Dependencias Boss
├── boss-lock.json     # Versoes instaladas das dependencias
└── requests.http      # Exemplos de chamadas HTTP
```

## Observacoes

- A pasta `modules/` e criada pelo `boss install` e nao precisa ser versionada.
- Arquivos gerados pelo Delphi, como `Win32/`, `Win64/` e `__history/`, tambem ficam fora do Git.
- A porta padrao da API e `9000`, definida em `Horse.dpr`.
