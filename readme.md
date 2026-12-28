# Hathor

Plugin em Ballerina para a [Iris](https://github.com/KillovSky/Iris) 2.0. Roda em um processo separado e usa os recursos da Iris pela rede: recebe as mensagens por Socket.IO e age pela API REST. Não é preciso alterar o código da Iris.

## Requisitos

- Ballerina Swan Lake 2201.10.0.
- Iris 2.0 em execução, com o plugin `iris/terminal` ativo (porta HTTP 3000 por padrão).

## Instalação

1. Em `settings/config.json`, preencha `commands.owners` com o seu número (DDI e DDD, só dígitos).
2. Informe a senha da Iris (`secretKey`) pela variável `IRIS_PASSWORD`. Se o usuário não for `User`, defina também `IRIS_USERNAME`.
3. Instale e execute:

```bash
export IRIS_PASSWORD='sua-senha'
bal build
JAVA_TOOL_OPTIONS=-Dfile.encoding=UTF-8 bal run
```

Envie `!balping` em um chat para testar.

## Comandos

| Comando | O que faz |
|---|---|
| `!balmenu` | Lista os comandos |
| `!balping` | Reage e responde |
| `!balenv` | Mostra os dados da mensagem |
| `!balgrupo` | Resumo do grupo |
| `!balapi <ação> {json}` | Qualquer ação do catálogo (dono) |

Os comandos de dono exigem que o remetente esteja em `commands.owners`. Em grupos que usam LID, cadastre o número do LID (veja `senderId` em `!balenv`).

## Criando um comando

```ballerina
// modules/commands/general.bal
function hello(iris:Client irisClient, iris:Message message) returns error? {
    return irisClient.reply(message, "Olá, " + message.senderName + "!");
}

// em registry(), no commands.bal
"ola": {run: hello}
```

Qualquer recurso da Iris é uma chamada do catálogo:

```ballerina
_ = check irisClient.api("presence", {chatId: message.chatId, presence: "composing"});
```

As ações, os campos de cada mensagem e as opções de configuração estão em [docs/PARAMETROS.md](docs/PARAMETROS.md). O funcionamento da conexão está em [docs/PROTOCOLO.md](docs/PROTOCOLO.md).

## Segurança

- Ações que alteram grupos, contas ou configuração ficam bloqueadas até `permissions.admin`.
- `permissions.exec` libera um shell **no servidor da Iris**; `permissions.eval` libera a execução de código na máquina do plugin. Ligue somente se precisar.
- Fora de `localhost`, use HTTPS.

## Estrutura

```
main.bal             ponto de entrada
modules/iris/        configuração, cliente REST, eventos Socket.IO e mensagem
modules/commands/    registro e comandos
modules/update/      checagem de versão
settings/            configuração e catálogo de ações
docs/                referência
```

## Limitações

- O Java 17 precisa estar em UTF-8. No Windows (PowerShell): `$env:JAVA_TOOL_OPTIONS="-Dfile.encoding=UTF-8"; bal run`.
- Os eventos chegam por long-polling HTTP, porque o cliente WebSocket do Ballerina 2201.10 perde quadros enviados em sequência.
- As mensagens são tratadas uma por vez.

## Licença

MIT. Veja [LICENSE](LICENSE).
