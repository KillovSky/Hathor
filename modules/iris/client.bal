import ballerina/http;
import ballerina/io;
import ballerina/url;

# Credenciais recusadas. Repetir a tentativa faz a Iris bloquear o IP.
public type AuthError distinct error;

type Action record {
    string method;
    string path;
    string[] required;
    string? permission;
};

type Request record {|
    string method;
    string path;
    map<json>? body;
|};

# Cliente autenticado, guiado pelo catálogo `settings/endpoints.json`.
public class Client {
    # Configuração em uso
    public final Config config;
    private final map<Action> actions;
    private final http:Client rest;
    private string? session = ();

    # Prepara o cliente. O login só acontece na primeira requisição.
    #
    # + config - configuração carregada
    # + catalog - caminho do endpoints.json
    # + return - erro de leitura ou de configuração
    public function init(Config config, string catalog) returns error? {
        self.config = config;
        self.actions = check (check io:fileReadJson(catalog)).cloneWithType();
        // Com HTTP/2 o cliente pede upgrade h2c, que a Iris trata como WebSocket e encerra.
        self.rest = config.iris.verifyTls
            ? check new (config.iris.url, timeout = 60, httpVersion = http:HTTP_1_1)
            : check new (config.iris.url, timeout = 60, httpVersion = http:HTTP_1_1,
                secureSocket = {enable: false});
    }

    # Executa uma ação (docs/PARAMETROS.md).
    #
    # + name - nome da ação, como `send`
    # + params - parâmetros da ação
    # + return - JSON da Iris, ou bytes em `media`
    public function api(string name, map<json> params = {}) returns json|byte[]|error {
        Request request = check self.prepare(name, params);
        string session = self.session ?: check self.login();
        http:Response response = check self.send(request, session);
        if response.statusCode == 401 {
            response = check self.send(request, check self.login());
        }
        if response.statusCode >= 300 {
            return error(string `${name}: HTTP ${response.statusCode} ${check response.getTextPayload()}`);
        }
        if name == "media" {
            return response.getBinaryPayload();
        }
        return response.getJsonPayload();
    }

    # Entrega cada mensagem recebida. Só retorna se o login for recusado.
    #
    # + onMessage - tratamento da mensagem
    # + return - o erro de autenticação
    public function listen(MessageHandler onMessage) returns error {
        return listenTo(self, onMessage);
    }

    # Faz um novo login.
    #
    # + return - a sessão criada
    function renewSession() returns string|error {
        return self.login();
    }

    # Responde citando a mensagem.
    #
    # + message - mensagem recebida
    # + text - texto da resposta
    # + return - erro do envio
    public function reply(Message message, string text) returns error? {
        _ = check self.api("send", {
            chatId: message.chatId,
            // Caractere invisível: impede um parceiro de reagir a respostas.
            text: "\u{200B}" + text,
            quotedMsgKey: message.key.toJson(),
            quotedBody: message.body,
            senderParticipant: message.senderId
        });
    }

    private function prepare(string name, map<json> params) returns Request|error {
        Action? action = self.actions[name];
        if action is () {
            return error("Ação desconhecida: " + name);
        }
        string? permission = action.permission;
        if permission is string && self.config.permissions[permission] != true {
            return error(string `'${name}' exige permissions.${permission} no config.json`);
        }
        map<json> rest = map from var [key, value] in params.entries()
            where value != ()
            select [key, value];
        string[] missing = action.required.filter(key => !rest.hasKey(key));
        if missing.length() > 0 {
            return error(string `'${name}' exige: ${string:'join(", ", ...missing)}`);
        }

        string path = action.path;
        foreach string key in rest.keys() {
            string mark = "{" + key + "}";
            int? at = path.indexOf(mark);
            if at is int {
                string value = check url:encode(rest.remove(key).toString(), "UTF-8");
                path = path.substring(0, at) + value + path.substring(at + mark.length());
            }
        }
        if action.method != "GET" && action.method != "DELETE" {
            return {method: action.method, path, body: rest};
        }
        string[] query = [];
        foreach [string, json] [key, value] in rest.entries() {
            query.push(key + "=" + check url:encode(value.toString(), "UTF-8"));
        }
        if query.length() > 0 {
            path += "?" + string:'join("&", ...query);
        }
        return {method: action.method, path, body: ()};
    }

    private function send(Request request, string session) returns http:Response|error {
        http:Request message = new;
        message.setHeader("Authorization", "Bearer " + session);
        map<json>? body = request.body;
        if body is map<json> {
            message.setJsonPayload(body);
        }
        return self.rest->execute(request.method, request.path, message);
    }

    private function login() returns string|error {
        if self.config.iris.password == "" {
            return error AuthError("Defina IRIS_PASSWORD ou iris.password.");
        }
        record {|string username; string password;|} credentials = {
            username: self.config.iris.username,
            password: self.config.iris.password
        };
        http:Response response = check self.rest->post("/login", credentials);
        if response.statusCode == 401 {
            return error AuthError("Login recusado pela Iris: " + check response.getTextPayload());
        }
        json payload = check response.getJsonPayload();
        string session = check payload.sessionId;
        self.session = session;
        return session;
    }
}
