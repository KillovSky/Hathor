import ballerina/lang.regexp;

# Identificação de uma mensagem no WhatsApp.
#
# + remoteJid - conversa
# + id - mensagem
# + fromMe - enviada pelo bot
public type Key record {
    string remoteJid;
    string id;
    boolean fromMe;
};

# Evento da Iris acrescido dos campos de comando. Campos opcionais ficam no registro aberto.
#
# + id - ID da mensagem
# + chatId - conversa
# + chatName - nome do grupo
# + isGroup - é grupo
# + senderId - autor
# + senderName - nome do autor
# + body - texto ou legenda
# + mediaType - tipo do conteúdo
# + fromMe - enviada pelo bot
# + key - chave para citação
# + isCmd - começa com um prefixo
# + prefix - prefixo usado
# + command - comando em minúsculas
# + arg - texto após o comando
# + args - argumentos separados
# + isOwner - autor está em `commands.owners`
public type Message record {
    string id;
    string chatId;
    string chatName;
    boolean isGroup;
    string senderId;
    string senderName;
    string body = "";
    string mediaType;
    boolean fromMe;
    Key key;
    boolean isCmd;
    string prefix;
    string command;
    string arg;
    string[] args;
    boolean isOwner;
};

function parseMessage(map<json> payload, Config config) returns Message|error {
    json body = payload["body"];
    var [prefix, command, arg] = splitCommand(body is string ? body : "", config.commands.prefixes);
    string sender = number(payload["senderId"].toString());

    map<json> data = payload.clone();
    data["isCmd"] = command != "";
    data["prefix"] = prefix;
    data["command"] = command;
    data["arg"] = arg;
    data["args"] = re `\s+`.split(arg).filter(word => word != "");
    data["isOwner"] = config.commands.owners.some(owner => number(owner) == sender);
    return data.cloneWithType();
}

function splitCommand(string body, string[] prefixes) returns [string, string, string] {
    foreach string prefix in prefixes {
        if prefix != "" && body.startsWith(prefix) {
            string rest = body.substring(prefix.length()).trim();
            regexp:Span? space = re `\s+`.find(rest);
            if space is () {
                return [prefix, rest.toLowerAscii(), ""];
            }
            string command = rest.substring(0, space.startIndex).toLowerAscii();
            return [prefix, command, rest.substring(space.endIndex)];
        }
    }
    return ["", "", ""];
}

function number(string jid) returns string {
    return re `[@:]`.split(jid)[0];
}
