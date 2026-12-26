"""Local protocol check with a synthetic iPad. Never transmit the desktop."""
import json
import socket
import struct
import subprocess
import sys


def send(peer, message):
    payload = json.dumps(message).encode()
    peer.sendall(struct.pack(">I", len(payload)) + payload)


def receive(stream):
    size, = struct.unpack(">I", stream.read(4))
    assert 0 < size < 4_000_000
    payload = stream.read(size)
    assert len(payload) == size
    return payload


with socket.socket() as server:
    server.bind(("127.0.0.1", 0))
    server.settimeout(10)
    server.listen(1)
    port = str(server.getsockname()[1])
    with subprocess.Popen([sys.argv[1], "--loopback", port], stdout=subprocess.PIPE) as sender:
        try:
            peer, _ = server.accept()
            peer.settimeout(8)
            with peer, peer.makefile("rb") as stream:
                send(peer, dict(type="hello", device="iPad", pixelsWide=640, pixelsHigh=480,
                                scale=2, pv=3))
                welcome = json.loads(receive(stream))
                assert welcome["type"] == "welcome" and welcome["pv"] == 3
                config = json.loads(receive(stream))
                assert config["type"] == "streamConfig" and config["codec"] == "h264"
                assert (config["width"], config["height"]) == (640, 480)
                frame = receive(stream)
                meta, separator, data = frame.partition(b"\x00\x00\x00\x01")
                assert "cap" in json.loads(meta) and separator and (data[0] & 31) == 7
                assert sender.stdout.readline().strip() == b"streaming"
                print(f"Loopback pv3: welcome, {config['codec']} 640x480, {len(frame)} bytes.")
                send(peer, {"type": "closing"})
                assert sender.wait(timeout=8) == 0
                print(sender.stdout.read().decode().strip())
        finally:
            if sender.poll() is None:
                sender.terminate()
