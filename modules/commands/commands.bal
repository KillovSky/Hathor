// Registro e despacho de comandos.
import Hathor.iris;

type Handler function (iris:Client irisClient, iris:Message message) returns error?;

type Command record {|
    Handler run;
    boolean ownerOnly = false;
|};

final string[] & readonly TRIGGERS = ["ballerina test 123 +@", "ballerinatest123+@"];

function registry() returns map<Command> => {
    "balmenu": {run: menu},
    "balping": {run: ping},
    "balenv": {run: showEnv},
    "balgrupo": {run: groupInfo},
    "balapi": {run: rawApi, ownerOnly: true}
};

# Executa o comando correspondente à mensagem, se houver.
#
# + irisClient - cliente da Iris
# + message - mensagem recebida
# + return - erro ao responder
public function dispatch(iris:Client irisClient, iris:Message message) returns error? {
    string body = message.body.toLowerAscii();
    if TRIGGERS.some(trigger => body.includes(trigger)) {
        return irisClient.reply(message, "✔️ OK!");
    }
    if !message.isCmd {
        return;
    }
    Command? command = registry()[message.command];
    if command is () {
        if irisClient.config.commands.unknownReply {
            return irisClient.reply(message, "Esse comando não existe ainda!");
        }
        return;
    }
    if command.ownerOnly && !message.isOwner {
        return;
    }
    Handler run = command.run;
    error? failure = run(irisClient, message);
    if failure is error {
        return irisClient.reply(message, truncate("❌ " + failure.message()));
    }
}

function truncate(string text) returns string {
    return text.length() > 3500 ? text.substring(0, 3500) : text;
}
