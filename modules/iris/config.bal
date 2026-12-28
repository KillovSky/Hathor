import ballerina/io;
import ballerina/os;

# Conteúdo de `settings/config.json`.
#
# + iris - endereço e credenciais da Iris
# + commands - prefixos, donos e resposta a comandos desconhecidos
# + permissions - ações sensíveis liberadas
# + updates - intervalo da checagem de versão
public type Config record {|
    record {|string url; string username; string password; boolean verifyTls;|} iris;
    record {|string[] prefixes; string[] owners; boolean unknownReply; boolean fromMe = false;|} commands;
    map<boolean> permissions;
    record {|int intervalSeconds;|} updates;
|};

# Lê a configuração e aplica as variáveis de ambiente `IRIS_*`.
#
# + path - caminho do config.json
# + return - a configuração, ou o erro de leitura
public function loadConfig(string path) returns Config|error {
    string content = check io:fileReadString(path);
    if content.startsWith("\u{FEFF}") {
        content = content.substring(1);
    }
    Config config = check (check content.fromJsonString()).cloneWithType();
    config.iris.url = setting("IRIS_URL", config.iris.url);
    config.iris.username = setting("IRIS_USERNAME", config.iris.username);
    config.iris.password = setting("IRIS_PASSWORD", config.iris.password);
    if config.iris.url.endsWith("/") {
        config.iris.url = config.iris.url.substring(0, config.iris.url.length() - 1);
    }
    return config;
}

function setting(string variable, string fallback) returns string {
    string value = os:getEnv(variable);
    return value == "" ? fallback : value;
}
