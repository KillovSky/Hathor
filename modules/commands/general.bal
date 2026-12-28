import Hathor.iris;

function menu(iris:Client irisClient, iris:Message message) returns error? {
    string[] names = registry().keys().map(name => message.prefix + name);
    return irisClient.reply(message, "Comandos Hathor:\n" + string:'join("\n", ...names));
}

function ping(iris:Client irisClient, iris:Message message) returns error? {
    _ = check irisClient.api("react", {
        chatId: message.chatId,
        msgId: message.id,
        emoji: "🏓",
        remoteJid: message.key.remoteJid,
        senderId: message.senderId
    });
    return irisClient.reply(message, "Pong! (Ballerina)");
}

function showEnv(iris:Client irisClient, iris:Message message) returns error? {
    return irisClient.reply(message, truncate(message.toJsonString()));
}

function groupInfo(iris:Client irisClient, iris:Message message) returns error? {
    if !message.isGroup {
        return irisClient.reply(message, "Use em um grupo.");
    }
    json response = <json>check irisClient.api("group", {chatId: message.chatId});
    string name = check response.group.name;
    string prefix = check response.group.prefix;
    int members = check response.group.memberCount;
    return irisClient.reply(message, string `${name}: ${members} membros, prefixo ${prefix}`);
}
