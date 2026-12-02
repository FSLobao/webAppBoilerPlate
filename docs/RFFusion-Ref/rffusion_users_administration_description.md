# Página administrativa

### `GET /users/`

Renderiza o diretório de usuários e exige uma identidade com papel ativo.

Filtros aceitos:

| Parâmetro | Tratamento |
|---|---|
| `email` | Comparação exata após `strip()` e `casefold()`. |
| `job_title` | Comparação exata; vazio desativa o filtro. |
| `department` | Comparação exata; vazio desativa o filtro. |
| `role` | `all`, `admin`, `developer` ou `none`. Valor inválido vira `all`. |
| `error` | Código ou mensagem de erro apresentada após redirecionamento. |
| `notice` | Código de sucesso apresentado após redirecionamento. |

Os filtros de dados são combinados com `AND`, a ordenação usa nome/e-mail e a consulta está limitada a `200` registros.

As opções dos componentes de e-mail, cargo e lotação também são lidas de `USERS`.

Implementação: `routes.py`, `service.py` e `users.py`.

## Operações administrativas

Apesar de estarem sob `/api/users`, continuam retornando redirecionamentos HTML.

### `POST /api/users/`

Cadastra usuário antes da primeira autenticação pelo proxy.

Parâmetros de formulário:

- `user_name`
- `user_email` — obrigatório e validado como e-mail.
- `job_title`
- `department`
- `location`
- `is_admin` — ativo quando o valor é `"1"`.
- `is_developer` — ativo quando o valor é `"1"`.

O e-mail é normalizado para minúsculas. Campos opcionais vazios viram `NULL`. E-mail duplicado causa erro de validação. Perfil e vínculos de papel são persistidos em uma transação.

### `POST /api/users/privileges`

Altera os privilégios de um usuário existente.

Parâmetros:

- `user_email`
- `is_admin`
- `is_developer`

Papéis desmarcados são desativados com `IS_ACTIVE = 0`; papéis marcados são inseridos ou reativados. O usuário deve existir.

### `POST /api/users/delete`

Exclui um usuário identificado por:

- `user_email`

A exclusão de `USERS` remove automaticamente os registros de `USER_ROLES` pela chave estrangeira `ON DELETE CASCADE`.

Implementação: `routes.py` e `users.py`.

# API de identidade e perfil

Esses endpoints pertencem ao blueprint `users_api` e não exigem papel administrativo.

## `GET /api/users` e `GET /api/users/`

Retorna `204`, sem corpo, expondo a identidade normalizada em cabeçalhos:

- `X-User-Name`
- `X-User-Email`
- `X-User-Job-Title`
- `X-User-Department`
- `X-User-Location`
- `X-User-Avatar-Url`
- `X-User-Roles`: `admin`, `dev` ou `user`

Não possui parâmetros. O banco é consultado pelo e-mail recebido do proxy para determinar o papel.

## `GET /api/users/me`

Retorna o perfil persistido em JSON.

Requisitos:

- identidade válida em `X-User-Email`.

Respostas:

- `200`: perfil completo;
- `401`: identidade do proxy ausente;
- `404`: usuário não encontrado;
- `500`: falha de consulta.

O objeto inclui todos os campos de `USERS`, além de:

- `NA_ROLE`
- `IS_ADMIN`
- `IS_DEVELOPER`

## `GET /api/users/login`

Endpoint de integração que retorna `200` sem corpo. O perfil JSON é colocado no cabeçalho:

- `X-User-Profile`

Sem identidade ou perfil, retorna o JSON `{}` nesse cabeçalho. Não possui parâmetros.

## `GET /api/users/avatar.svg`

Gera um SVG com as iniciais do primeiro e último nome. Se não houver nome, usa a inicial do e-mail. Para usuário anônimo, utiliza o avatar genérico.

A resposta usa:

- `Cache-Control: private, no-store`
- `X-Content-Type-Options: nosniff`

Implementação completa: `routes.py`.

# Interface consumidora

A tela `users.html`:

- usa `GET /users/` para filtros e listagem;
- envia `POST /api/users/` pelo diálogo **Cadastrar usuário**;
- envia `POST /api/users/privileges` pelo diálogo **Gerenciar**;
- envia `POST /api/users/delete` pelo diálogo **Excluir**.

O JavaScript `users_page.js` somente prepara os diálogos, autocomplete e campos enviados pelos formulários.

A página é acessada pelo menu principal, menu lateral e cartão da página inicial. Ela aparece apenas para usuários com papel ativo: `base.html` e `index.html`.

O cabeçalho usa diretamente `GET /api/users/avatar.svg` como fallback de avatar. Se houver uma foto válida, ela é sobreposta ao SVG inicial: `base.html`.

O appEventos **não consome atualmente `/api/users/login`**: o NGINX encaminha diretamente o `X-User-Profile` fornecido pelo F5 para `/rffusion/eventos/`, sem passar pelo Flask. Isso está documentado em `ARCHITECTURE.md`.

# Sincronização automática da identidade

Todos os requests passam por `load_request_identity()`, inclusive requests públicos da API. A identidade é obtida dos cabeçalhos:

- `X-User-Email`
- `X-User-Name`
- `X-User-Job-Title`
- `X-User-Department`
- `X-User-Location`
- `X-User-Avatar-Url`

Quando o e-mail é válido, o perfil é criado ou atualizado em `USERS` antes do guarda de acesso. Consequentemente, uma identidade sem papel pode ser registrada, mas continua recebendo `403` ao acessar módulos protegidos.

A sincronização não concede papéis. Um usuário só adquire acesso quando possui vínculo ativo em `USER_ROLES`.

Implementação: `app.py` e `service.py`.

# Banco de dados atual

O runtime utiliza PostgreSQL, schema `WEBFUSION`, conexão por `psycopg` e `search_path` isolado: `connection.py`.

## `WEBFUSION.USERS`

Campos utilizados:

- `ID_USER`
- `NA_USER_NAME`
- `NA_USER_EMAIL` — chave única
- `NA_JOB_TITLE`
- `NA_DEPARTMENT`
- `NA_LOCATION`
- `NA_URL_PROFILE_IMG`
- `DT_CREATED_AT`
- `DT_UPDATED_AT`

## `WEBFUSION.USER_ROLES`

Representa os vínculos dos papéis:

- `ID_USER`
- `NA_ROLE`: `admin` ou `developer`
- `IS_ACTIVE`
- `DT_CREATED_AT`
- `DT_UPDATED_AT`

A chave primária é `(ID_USER, NA_ROLE)`, permitindo os dois papéis simultaneamente. O papel efetivo `NA_ROLE` prioriza `admin`.

Schema atual: `createWebFusionDB.sql`.
