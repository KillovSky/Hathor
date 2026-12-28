// Hathor é um plugin em Ballerina para a Iris.
import Hathor.commands;
import Hathor.iris;
import Hathor.update;

import ballerina/io;

public function main() returns error? {
    // Em Java 17, um locale sem UTF-8 corrompe acentos e emojis ao serializar JSON.
    if "ç".toJsonString().toBytes().length() != 4 {
        return error("A JVM nao esta em UTF-8. Defina JAVA_TOOL_OPTIONS=-Dfile.encoding=UTF-8.");
    }
    iris:Config config = check iris:loadConfig("settings/config.json");
    iris:Client irisClient = check new (config, "settings/endpoints.json");

    int interval = config.updates.intervalSeconds;
    if interval > 0 {
        _ = start update:watch(<decimal>interval);
    }

    error failure = irisClient.listen(function(iris:Message message) returns error? {
        if !message.fromMe || (config.commands.fromMe && !message.body.startsWith("\u{200B}")) {
            check commands:dispatch(irisClient, message);
        }
    });
    io:println(failure.message());
    // panic também encerra a tarefa de atualização.
    panic failure;
}
