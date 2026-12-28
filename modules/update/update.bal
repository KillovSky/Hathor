// Avisa quando há outra versão publicada.
import ballerina/http;
import ballerina/io;
import ballerina/lang.runtime;

type Release record {
    string version;
    string build_date;
    string build_name;
    string homepage;
};

# Verifica a versão a cada intervalo.
#
# + interval - segundos entre verificações
public function watch(decimal interval) {
    while true {
        error? failure = compareReleases();
        if failure is error {
            io:println("Não foi possível verificar a versão: " + failure.message());
        }
        runtime:sleep(interval);
    }
}

function compareReleases() returns error? {
    Release current = check (check io:fileReadJson("package.json")).cloneWithType();
    http:Client github = check new ("https://raw.githubusercontent.com", timeout = 10);
    string body = check github->get("/KillovSky/Hathor/main/package.json");
    Release published = check body.fromJsonStringWithType();
    if [current.version, current.build_date, current.build_name] !=
            [published.version, published.build_date, published.build_name] {
        io:println(string `Versão publicada: ${published.version} (${published.build_name}) ${published.homepage}`);
    }
}
