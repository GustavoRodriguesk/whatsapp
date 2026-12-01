# VerdeChat — Aplicativo de Mensagens Instantâneas (Flutter + PHP 8.2+ + MySQL)

Aplicativo de mensagens instantâneas inspirado no WhatsApp, construído com **Flutter + Dart** no frontend (executado localmente em dois computadores físicos diferentes via `flutter run`) e **API REST em PHP 8.3 + Apache (Docker)** hospedada no **Render**, conectada a um banco de dados **MySQL** externo administrado via **phpMyAdmin**.

---

## 1. Arquitetura do Sistema

```text
+---------------------------+          HTTPS REST API          +-------------------------------+
| Computador 1 (Flutter)    |  ----------------------------->  |                               |
| Conta: Usuário A          |  <-----------------------------  |  Backend PHP 8.3 + Apache     |
| Polling inteligente (2-4s)|                                  |  (Docker no Render)           |
+---------------------------+                                  |  Escuta na porta $PORT        |
                                                               |  PDO + Prepared Statements    |
+---------------------------+          HTTPS REST API          |                               |
| Computador 2 (Flutter)    |  ----------------------------->  +---------------+---------------+
| Conta: Usuário B          |  <-----------------------------                  |
| Polling inteligente (2-4s)|                                                  | PDO MySQL (TCP 3306)
+---------------------------+                                                  v
                                                               +-------------------------------+
                                                               | Banco MySQL Externo           |
                                                               | (Administrado via phpMyAdmin) |
                                                               | UTF-8 (utf8mb4_unicode_ci)    |
                                                               +-------------------------------+
```

**Regras arquiteturais atendidas:**
- Nenhum aplicativo Flutter acessa o MySQL diretamente; toda comunicação passa pela API PHP via HTTPS.
- O frontend Flutter **não** é hospedado e **não** utiliza Flutter Web nem exige geração de APK (execução direta via `flutter run`).
- O backend utiliza exclusivamente **PHP 8.2+**, sem Node.js e sem Python.
- As credenciais do MySQL **nunca** ficam no código-fonte; são injetadas por variáveis de ambiente no Render.

---

## 2. Estrutura de Arquivos

```text
.
├── backend/
│   ├── docker/
│   │   ├── apache-vhost.conf
│   │   └── entrypoint.sh
│   ├── public/
│   │   ├── .htaccess
│   │   └── index.php
│   ├── src/
│   │   ├── config/          # Config.php (.env) e Database.php (PDO)
│   │   ├── controllers/     # Auth, User, Conversation, Message, Health
│   │   ├── middleware/      # CorsMiddleware, AuthMiddleware
│   │   ├── repositories/    # Consultas PDO com prepared statements
│   │   ├── services/        # Regras de negócio e validações
│   │   └── support/         # Router, Request, Response, HttpException
│   ├── .dockerignore
│   ├── .env.example
│   ├── composer.json
│   └── Dockerfile
├── database/
│   └── schema.sql           # Script completo para importação no phpMyAdmin
├── flutter_app/
│   ├── lib/
│   │   ├── core/
│   │   │   ├── constants/   # ApiConstants
│   │   │   ├── network/     # ApiClient, ApiException
│   │   │   ├── services/    # SecureStorageService, ServerConfigService, SmartPollingService
│   │   │   └── theme/       # AppTheme
│   │   ├── models/          # UserModel, ConversationModel, MessageModel
│   │   ├── providers/       # AuthProvider, ContactsProvider, ConversationsProvider, ChatProvider
│   │   ├── repositories/    # Auth, User, Conversation, Message
│   │   ├── screens/         # Splash, Login, Register, Conversations, Contacts, Chat, Profile, Settings
│   │   ├── widgets/         # UserAvatar, MessageBubble, MessageStatusIcon, ConversationTile, AppBrandLogo
│   │   └── main.dart
│   └── pubspec.yaml
├── render.yaml
└── README.md
```

---

## 3. Banco de Dados MySQL (phpMyAdmin e Acesso Remoto)

### 3.1. Importação no phpMyAdmin
1. Acesse o **phpMyAdmin** do seu provedor MySQL.
2. Crie ou selecione o banco de dados desejado com collation `utf8mb4_unicode_ci`.
3. Vá na aba **Importar** (*Import*).
4. Selecione o arquivo `database/schema.sql` e clique em **Executar** (*Go*).
5. Confirme que as 6 tabelas foram criadas:
   - `users`
   - `user_tokens`
   - `conversations`
   - `conversation_participants`
   - `messages`
   - `message_reads`

### 3.2. Configuração de Acesso Remoto para o Render
Como o backend PHP ficará hospedado no Render e o MySQL em um servidor externo, o provedor MySQL **precisa aceitar conexões remotas** na porta `3306` (ou a porta configurada pelo provedor).

Checklist obrigatório no provedor MySQL:
1. **Acesso Remoto (Remote MySQL / Whitelist de IPs):**
   - No painel do seu provedor (cPanel/DirectAdmin/Plesk/Aiven/Railway/etc.), libere acesso remoto ao MySQL.
   - Os servidores do Render utilizam IPs de saída dinâmicos (a menos que você configure IPs estáticos pagos). Por isso:
     - Se o provedor permitir lista de IPs do Render, adicione os **Outbound IP Addresses** exibidos no painel do serviço no Render (`Settings -> Outbound IP Addresses`).
     - Caso seu provedor exija wildcard ou permita `%`, adicione `%` na lista de hosts autorizados (protegido por usuário/senha forte e, se suportado, SSL).
2. **Permissões do Usuário do Banco:**
   - O usuário configurado em `DB_USERNAME` deve possuir privilégios de `SELECT, INSERT, UPDATE, DELETE` no banco `DB_DATABASE` a partir do host remoto (`'seu_usuario'@'%'` ou dos IPs de saída do Render):
     ```sql
     CREATE USER 'verdechat_user'@'%' IDENTIFIED BY 'SENHA_FORTE_AQUI';
     GRANT SELECT, INSERT, UPDATE, DELETE ON seu_banco.* TO 'verdechat_user'@'%';
     FLUSH PRIVILEGES;
     ```
3. **Firewall / Porta:**
   - A porta TCP do MySQL (`3306` ou a informada pelo provedor) precisa estar aberta para conexões externas provenientes do Render.
4. **SSL Opcional:**
   - Caso o provedor MySQL exija conexão TLS/SSL (ex.: Aiven, Azure, DigitalOcean), informe `DB_SSL_CA=/etc/ssl/certs/ca-certificates.crt` e `DB_SSL_VERIFY=false` (ou o caminho do certificado) nas variáveis de ambiente do Render.

> **Importante:** Nunca conecte os aplicativos Flutter diretamente ao MySQL nem exponha credenciais do banco no código Flutter.

---

## 4. Deploy do Backend PHP no Render (Docker)

### 4.1. Subir o código para o GitHub/GitLab
Envie este repositório (incluindo `backend/`, `database/` e `render.yaml`) para um repositório Git.

### 4.2. Criar o Web Service no Render
Você pode usar o Blueprint (`render.yaml`) ou configurar manualmente:
1. No painel do **Render**, clique em **New + -> Web Service**.
2. Conecte seu repositório Git.
3. Configure:
   - **Language / Runtime:** `Docker`
   - **Root Directory:** `backend`
   - **Dockerfile Path:** `./Dockerfile`
   - **Health Check Path:** `/api/health`
4. Em **Environment Variables**, cadastre:
   - `APP_ENV` = `production`
   - `APP_DEBUG` = `false`
   - `DB_HOST` = *(host do seu MySQL externo)*
   - `DB_PORT` = `3306` *(ou a porta do seu provedor)*
   - `DB_DATABASE` = *(nome do banco MySQL)*
   - `DB_USERNAME` = *(usuário do banco)*
   - `DB_PASSWORD` = *(senha do usuário)*
   - `DB_CHARSET` = `utf8mb4`
   - `CORS_ALLOWED_ORIGINS` = `*`
5. Clique em **Create Web Service**.
   - O container `php:8.3-apache` lê automaticamente a variável `PORT` injetada pelo Render no script `backend/docker/entrypoint.sh` e configura o Apache para escutar exatamente nessa porta.

### 4.3. Teste de Conexão do Deploy
Após o deploy concluir, acesse no navegador ou via `curl`:
```text
https://SEU-SERVICO.onrender.com/api/health
```
Resposta esperada (`HTTP 200`):
```json
{
  "success": true,
  "message": "API e MySQL operacionais.",
  "data": {
    "status": "healthy",
    "php_version": "8.3.x",
    "db_connected": true,
    "db_error": null
  }
}
```
Se `db_connected` for `false`, verifique `db_error` (ou as regras de firewall/IP remoto no provedor MySQL).

### 4.4. Alternativas ao Render (mantendo PHP 8.3 + Docker)
Caso o plano gratuito do Render apresente hibernação (*cold start* de ~30–50s após 15 min de inatividade) ou alguma limitação de rede no seu ambiente, o mesmo `backend/Dockerfile` funciona sem alterações em:
- **Railway** (deploy via `backend/Dockerfile` com as mesmas variáveis `DB_*` e `PORT`)
- **Fly.io** (`fly launch` dentro de `backend/`)
- **Koyeb** (Docker Web Service apontando para `backend/Dockerfile`)

---

## 5. Execução nos Dois Computadores (Flutter Local)

> **Nota para Windows:** Ao executar `flutter run -d windows` pela primeira vez em uma máquina Windows, plugins com suporte nativo (como `flutter_secure_storage`) exigem que o **Modo de Desenvolvedor** do Windows esteja ativado (`start ms-settings:developers`).

### Computador 1 (Usuário A)
1. Instale o Flutter SDK (3.x+) e clone/baixe este projeto.
2. Entre na pasta do aplicativo:
   ```bash
   cd flutter_app
   flutter pub get
   ```
3. Execute apontando para a URL pública HTTPS da sua API no Render:
   ```bash
   flutter run --dart-define=API_BASE_URL=https://SEU-SERVICO.onrender.com
   ```
   *(Você também pode editar `defaultBaseUrl` em `flutter_app/lib/core/constants/api_constants.dart` ou configurar diretamente na tela **Configurações** tocando no ícone de engrenagem na tela de Login).*
4. Crie uma conta (ex.: **Usuário A**).

### Computador 2 (Usuário B)
1. Em outro computador físico (mesmo em outra rede/internet), instale o Flutter SDK e baixe o mesmo projeto.
2. Entre em `flutter_app` e execute:
   ```bash
   cd flutter_app
   flutter pub get
   flutter run --dart-define=API_BASE_URL=https://SEU-SERVICO.onrender.com
   ```
3. Crie outra conta (ex.: **Usuário B**).

---

## 6. Roteiro dos 6 Testes Obrigatórios

1. **Teste 1 (Envio e recebimento automático):** No Computador 1, pesquise o Usuário B pelo nome ou telefone, inicie a conversa e envie `"Olá, tudo bem?"`. Em até ~2–4 segundos o Computador 2 exibe a mensagem automaticamente via polling incremental (`/api/messages/sync`).
2. **Teste 2 (Resposta em tempo real):** No Computador 2, responda `"Tudo ótimo!"`. A resposta aparece automaticamente no Computador 1 e os ícones de confirmação da mensagem anterior mudam para lido (dois traços azuis).
3. **Teste 3 (Persistência ao reabrir):** Feche os aplicativos nos dois computadores e execute `flutter run` novamente. A sessão permanece autenticada pelo token armazenado em `FlutterSecureStorage` e todo o histórico de mensagens continua disponível a partir do MySQL.
4. **Teste 4 (Mensagens alternadas sem duplicação):** Envie várias mensagens seguidas de ambos os lados; todas mantêm a ordem cronológica por `id` e sem duplicações.
5. **Teste 5 (Redes diferentes):** Conecte o Computador 1 e o Computador 2 em redes distintas (ex.: Wi-Fi residencial e 4G/5G roteado) e repita os envios pela URL HTTPS do Render.
6. **Teste 6 (Segurança contra acesso não autorizado):** Crie um terceiro usuário C e tente consultar ou enviar mensagens para o `conversation_id` da conversa entre A e B (`GET /api/messages?conversation_id=...` com o token de C). A API PHP bloqueia retornando **HTTP 403 Forbidden**.

---

## 7. Endpoints da API REST PHP

| Método | Rota | Autenticação | Descrição |
|---|---|---|---|
| `GET` | `/api/health` | Não | Verifica saúde da API e conexão MySQL |
| `POST` | `/api/auth/register` | Não | Cadastro de usuário (`password_hash`) e emissão de token |
| `POST` | `/api/auth/login` | Não | Login (`password_verify`) por e-mail ou telefone |
| `POST` | `/api/auth/logout` | Bearer Token | Revoga o token atual no banco |
| `GET` | `/api/auth/me` | Bearer Token | Retorna dados do usuário autenticado |
| `GET` | `/api/users` | Bearer Token | Lista usuários cadastrados (exceto o atual) |
| `GET` | `/api/users/search?q=` | Bearer Token | Pesquisa usuários por nome ou telefone |
| `PUT` | `/api/users/me` | Bearer Token | Atualiza nome, telefone e URL da foto de perfil |
| `GET` | `/api/conversations` | Bearer Token | Lista conversas ordenadas por atividade com não lidas |
| `POST` | `/api/conversations` | Bearer Token | Inicia ou recupera conversa única entre 2 usuários |
| `GET` | `/api/messages` | Bearer Token | Histórico da conversa (valida participação) |
| `POST` | `/api/messages` | Bearer Token | Envia mensagem (valida participação) |
| `POST` | `/api/messages/read` | Bearer Token | Marca mensagens recebidas como lidas |
| `GET` | `/api/messages/sync` | Bearer Token | Polling inteligente (`after_id`, novas mensagens e status) |

---

## 8. Execução Local para Desenvolvimento (Opcional)

Caso queira rodar o backend PHP localmente antes do deploy no Render:
```bash
cd backend
cp .env.example .env
# Preencha DB_HOST, DB_PORT, DB_DATABASE, DB_USERNAME e DB_PASSWORD no .env
composer install
php -S 127.0.0.1:8088 -t public public/index.php
```
E no Flutter:
```bash
cd flutter_app
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8088
```
