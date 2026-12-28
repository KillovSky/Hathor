import ballerina/http;
import ballerina/io;
import ballerina/lang.runtime;

# Função chamada a cada mensagem recebida.
public type MessageHandler function (Message message) returns error?;

# Entrega cada mensagem recebida, reconectando com espera exponencial.
#
# + irisClient - cliente autenticado
# + onMessage - tratamento da mensagem
# + return - somente quando o login é recusado
function listenTo(Client irisClient, MessageHandler onMessage) returns error {
    decimal delay = 1;
    while true {
        Connection connection = new (irisClient, onMessage);
        error failure = connection.run();
        if failure is AuthError {
            return failure;
        }
        delay = connection.established ? 1 : delay;
        io:println(string `Sem conexão (${failure.message()}). Nova tentativa em ${delay}s.`);
        runtime:sleep(delay);
        delay = decimal:min(delay * 2, 60);
    }
}

// Uma conexão Socket.IO (Engine.IO v4) por long-polling, do login até o primeiro erro.
// O cliente WebSocket do Ballerina 2201.10 deixa de entregar quadros enviados em sequência,
// por isso este parceiro não usa o transporte WebSocket.
class Connection {
    boolean established = false;
    private final Client irisClient;
    private final MessageHandler onMessage;
    private string path = "/socket.io/?EIO=4&transport=polling";
    private map<string> headers = {};

    function init(Client irisClient, MessageHandler onMessage) {
        self.irisClient = irisClient;
        self.onMessage = onMessage;
    }

    function run() returns error {
        http:Client|error transport = self.open();
        if transport is error {
            return transport;
        }
        while true {
            error? failure = self.poll(transport);
            if failure is error {
                return failure;
            }
        }
    }

    private function open() returns http:Client|error {
        // A Iris pode ter reiniciado desde a última conexão, então a sessão é renovada.
        self.headers = {"Cookie": "terminal_sid=" + check self.irisClient.renewSession()};
        Config config = self.irisClient.config;
        // O servidor responde ao menos a cada 25 s (ping), então 60 s de silêncio é queda.
        http:Client transport = config.iris.verifyTls
            ? check new (config.iris.url, timeout = 60, httpVersion = http:HTTP_1_1)
            : check new (config.iris.url, timeout = 60, httpVersion = http:HTTP_1_1,
                secureSocket = {enable: false});

        string handshake = check transport->get(self.path, self.headers);
        record {string sid;} opened = check handshake.substring(1).fromJsonStringWithType();
        self.path += "&sid=" + opened.sid;
        check self.emit(transport, "40");
        return transport;
    }

    // Busca os pacotes pendentes; o servidor separa vários com o caractere U+001E.
    private function poll(http:Client transport) returns error? {
        string payload = check transport->get(self.path, self.headers);
        foreach string packet in re `\u{1e}`.split(payload) {
            if packet == "2" {
                check self.emit(transport, "3");
            } else if packet.startsWith("40") {
                self.established = true;
                io:println("Conectado à Iris.");
            } else if packet.startsWith("1") || packet.startsWith("41") || packet.startsWith("44")
                    || packet.startsWith("42[\"error\"") {
                return error("conexão encerrada pela Iris");
            } else if packet.startsWith("42[\"whatsapp:message\",") {
                self.deliver(packet.substring(2));
            }
        }
    }

    private function emit(http:Client transport, string packet) returns error? {
        http:Response response = check transport->post(self.path, packet, self.headers);
        if response.statusCode != 200 {
            return error(string `Socket.IO recusou o pacote: HTTP ${response.statusCode}`);
        }
    }

    private function deliver(string event) {
        error? outcome = self.parseAndHandle(event);
        if outcome is error {
            io:println("Erro ao processar a mensagem: " + outcome.message());
        }
    }

    private function parseAndHandle(string event) returns error? {
        [string, map<json>] [_, payload] = check event.fromJsonStringWithType();
        MessageHandler handler = self.onMessage;
        check handler(check parseMessage(payload, self.irisClient.config));
    }
}
