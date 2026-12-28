# Protocolo entre a Iris 2.0 e o parceiro

1. **Login:** `POST /login` com `{"username","password"}` devolve `sessionId` (validade padrão: 1 h).
2. **REST:** todas as ações usam `Authorization: Bearer <sessionId>`. Ao receber 401, o parceiro faz login de novo e repete uma vez.
3. **Eventos:** Socket.IO por long-polling em `/socket.io/?EIO=4&transport=polling`, com `Cookie: terminal_sid=<sessionId>`.

| Passo | Requisição |
|---|---|
| Abrir | `GET` devolve `0{"sid":…}` |
| Entrar | `POST …&sid=<sid>` com `40` |
| Receber | `GET …&sid=<sid>` repetido; vários pacotes vêm separados por U+001E |
| Ping (`2`) | `POST` com `3` |
| `42["whatsapp:message",{…}]` | mensagem nova |
| `42["error",…]`, `41` ou `1` | sessão recusada ou encerrada: reconectar |

Os demais eventos (`history`, `log`, `whatsapp:history`, `whatsapp:command`) são ignorados de propósito: o histórico é reenviado a cada conexão e reprocessá-lo repetiria respostas. Os eventos `log` e `history` incluem também os logs internos da Iris, então chegam com frequência e podem ser grandes.

## Modos de conexão da Iris

| Modo | Caminho | Autenticação | Entrega |
|---|---|---|---|
| REST | rotas de `PARAMETROS.md` | `Authorization: Bearer` ou cookie `terminal_sid` | resposta de cada ação |
| Socket.IO | `/socket.io/?EIO=4` com `transport=websocket` ou `polling` | cookie `terminal_sid` ou `auth.sessionId` | todos os eventos |
| WebSocket nativo | `/messages` (sem parâmetros na URL) | `Authorization: Bearer` ou cookie `terminal_sid` | `connected`, `message` e `command` |

Mensagens do próprio número chegam em `whatsapp:message` com `fromMe: true` e são ignoradas por padrão. Com `commands.fromMe: true`, o parceiro também atende comandos enviados por esse número.

- As respostas dos parceiros começam com um caractere invisível (U+200B), e nenhuma mensagem `fromMe` marcada assim é processada. Isso evita laços.
- As respostas da própria Iris não têm a marca. Se ela repetir texto de terceiros, esse texto pode acionar um parceiro como se viesse do seu número.
- Comandos de dono continuam exigindo que o `senderId` da mensagem esteja em `commands.owners`. Pelo item anterior, só inclua o número da Iris se isso for seguro no seu uso.

## Sobre `/messages` e `/send`

O WebSocket `/messages` avisa de cada mensagem e comando com uma linha de texto (`{type, line, at}`), sem `chatId`, `id` ou `key` e cortada em 120 caracteres. Serve para acompanhar o bot, mas não para responder; só o `whatsapp:message` do Socket.IO traz a mensagem completa. A rota legada `/send` converte objetos em texto JSON.

## Cuidados
- Login errado não é repetido. A Iris escalona o bloqueio do IP a cada falha.
- Um único endereço. A sessão é presa ao IP que fez login.
- Rede. Fora de `localhost`, use HTTPS: a senha trafega no login.
- Mensagens perdidas enquanto o parceiro está desconectado não são reprocessadas.
