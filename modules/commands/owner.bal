import Hathor.iris;

// !balapi <ação> {json}
function rawApi(iris:Client irisClient, iris:Message message) returns error? {
    int? space = message.arg.indexOf(" ");
    string action = space is () ? message.arg : message.arg.substring(0, space);
    string raw = space is () ? "{}" : message.arg.substring(space + 1);
    map<json>|error params = raw.fromJsonStringWithType();
    if params is error {
        return error("JSON inválido: esperado um objeto");
    }

    json|byte[] result = check irisClient.api(action, params);
    string text = result is byte[] ? string `${result.length()} bytes` : result.toJsonString();
    return irisClient.reply(message, truncate(text));
}
