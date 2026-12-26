"""Stands in for the Discord app: listens at SOCKET, answers one game, and prints what the game sends."""
import json
import re
import socket
import struct
import sys

HANDSHAKE, FRAME = 0, 1
server = socket.socket(socket.AF_UNIX)
server.bind(sys.argv[1])
server.listen(1)
server.settimeout(30)
game, _ = server.accept()
game.settimeout(30)


def read(size):
    data = b""
    while len(data) < size:
        part = game.recv(size - len(data))
        if not part:
            sys.exit()  # the game has ended
        data += part
    return data


def send(opcode, message):
    data = json.dumps(message, ensure_ascii=False).encode()
    game.sendall(struct.pack("<II", opcode, len(data)) + data)


def event(name, data):
    send(FRAME, {"cmd": "DISPATCH", "evt": name, "data": data})


user = {"id": "123456789012345678", "username": "Härness ⚔", "discriminator": "0001", "avatar": "abc"}
while True:
    opcode, size = struct.unpack("<II", read(8))
    text = read(size).decode()
    message = json.loads(text)
    # which subscriptions come first is up to the threads, so the test sorts; numbers of the process and the message vary
    print(opcode, re.sub(r'"nonce":"\d+"', '"nonce":"N"', re.sub(r'"pid":\d+', '"pid":0', text)), flush=True)
    if opcode == HANDSHAKE:
        event("READY", {"v": 1, "user": user})
    elif message.get("cmd") == "SET_ACTIVITY":
        event("ACTIVITY_JOIN", {"secret": "join me"})
        event("ACTIVITY_SPECTATE", {"secret": "look at me"})
        event("ACTIVITY_JOIN_REQUEST", {"user": user})
    elif message.get("cmd") == "SEND_ACTIVITY_JOIN_INVITE":
        send(FRAME, {"nonce": message["nonce"], "evt": "ERROR", "data": {"code": 4000, "message": "Go away"}})
