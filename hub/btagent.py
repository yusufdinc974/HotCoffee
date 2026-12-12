"""A Bluetooth pairing agent for BlueZ, talking to the shell over stdin/stdout.

Keyboards, phones and some headsets ask for a code while pairing. Hyprland
has no agent of its own (GNOME's is not running), so without one such a
pairing simply fails. This one registers as the default agent and turns
every question into a JSON line on stdout:

  {"id": 3, "kind": "confirm", "device": "Pixel 8", "passkey": "123456"}

and waits for the answer as a JSON line on stdin:

  {"id": 3, "answer": "yes"}        (or "no", or the PIN / passkey typed)

kinds: confirm (do the codes match?), authorize (allow this device?),
pin / passkey (type the code shown on the device), show-pin / show-passkey
(type this code on the device; no answer), cancel (the question went away).
"""
import json
import sys

import dbus
import dbus.mainloop.glib
import dbus.service
from gi.repository import GLib

BUS = "org.bluez"
AGENT_PATH = "/org/hotcoffee/btagent"
CAPABILITY = "KeyboardDisplay"


class Rejected(dbus.DBusException):
    _dbus_error_name = "org.bluez.Error.Rejected"


class Canceled(dbus.DBusException):
    _dbus_error_name = "org.bluez.Error.Canceled"


def say(message):
    sys.stdout.write(json.dumps(message) + "\n")
    sys.stdout.flush()


class Agent(dbus.service.Object):
    def __init__(self, bus):
        super().__init__(bus, AGENT_PATH)
        self.bus = bus
        self.next_id = 0
        self.waiting = {}      # id -> (kind, reply, error)

    def name_of(self, device):
        try:
            props = dbus.Interface(self.bus.get_object(BUS, device), "org.freedesktop.DBus.Properties")
            return str(props.Get("org.bluez.Device1", "Alias"))
        except dbus.DBusException:
            return str(device).rsplit("/", 1)[-1].replace("dev_", "").replace("_", ":")

    def ask(self, kind, device, reply, error, **extra):
        self.next_id += 1
        self.waiting[self.next_id] = (kind, reply, error)
        say(dict(id=self.next_id, kind=kind, device=self.name_of(device), **extra))

    def answer(self, line):
        try:
            data = json.loads(line)
        except ValueError:
            return
        kind, reply, error = self.waiting.pop(data.get("id"), (None, None, None))
        if not kind:
            return
        answer = str(data.get("answer", ""))
        if answer in ("", "no"):
            error(Rejected("Rejected by the user"))
        elif kind == "pin":
            reply(dbus.String(answer))
        elif kind == "passkey":
            try:
                reply(dbus.UInt32(int(answer)))
            except ValueError:
                error(Rejected("Not a number"))
        else:
            reply()

    # ---------- org.bluez.Agent1 ----------
    @dbus.service.method("org.bluez.Agent1", in_signature="", out_signature="")
    def Release(self):
        pass

    @dbus.service.method("org.bluez.Agent1", in_signature="o", out_signature="s", async_callbacks=("reply", "error"))
    def RequestPinCode(self, device, reply, error):
        self.ask("pin", device, reply, error)

    @dbus.service.method("org.bluez.Agent1", in_signature="o", out_signature="u", async_callbacks=("reply", "error"))
    def RequestPasskey(self, device, reply, error):
        self.ask("passkey", device, reply, error)

    @dbus.service.method("org.bluez.Agent1", in_signature="os", out_signature="")
    def DisplayPinCode(self, device, pincode):
        say({"id": 0, "kind": "show-pin", "device": self.name_of(device), "code": str(pincode)})

    @dbus.service.method("org.bluez.Agent1", in_signature="ouq", out_signature="")
    def DisplayPasskey(self, device, passkey, entered):
        say({"id": 0, "kind": "show-passkey", "device": self.name_of(device), "code": "%06d" % passkey, "entered": int(entered)})

    @dbus.service.method("org.bluez.Agent1", in_signature="ou", out_signature="", async_callbacks=("reply", "error"))
    def RequestConfirmation(self, device, passkey, reply, error):
        self.ask("confirm", device, reply, error, passkey="%06d" % passkey)

    @dbus.service.method("org.bluez.Agent1", in_signature="o", out_signature="", async_callbacks=("reply", "error"))
    def RequestAuthorization(self, device, reply, error):
        self.ask("authorize", device, reply, error)

    @dbus.service.method("org.bluez.Agent1", in_signature="os", out_signature="")
    def AuthorizeService(self, device, uuid):
        pass   # a paired device may use its services

    @dbus.service.method("org.bluez.Agent1", in_signature="", out_signature="")
    def Cancel(self):
        for key, (_, _, error) in list(self.waiting.items()):
            self.waiting.pop(key)
        say({"id": 0, "kind": "cancel"})


def main():
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SystemBus()
    agent = Agent(bus)
    manager = dbus.Interface(bus.get_object(BUS, "/org/bluez"), "org.bluez.AgentManager1")
    manager.RegisterAgent(AGENT_PATH, CAPABILITY)
    manager.RequestDefaultAgent(AGENT_PATH)
    say({"id": 0, "kind": "ready"})
    loop = GLib.MainLoop()

    def on_input(source, condition):
        line = sys.stdin.readline()
        if not line:          # the shell went away
            loop.quit()
            return False
        agent.answer(line)
        return True
    GLib.io_add_watch(sys.stdin, GLib.IO_IN | GLib.IO_HUP, on_input)

    def stay_default():
        # another agent (a test copy, a settings app) may have taken the
        # default spot and gone; ask for it back now and then
        try:
            manager.RequestDefaultAgent(AGENT_PATH)
        except dbus.DBusException:
            pass
        return True
    GLib.timeout_add_seconds(60, stay_default)
    try:
        loop.run()
    finally:
        try:
            manager.UnregisterAgent(AGENT_PATH)
        except dbus.DBusException:
            pass


if __name__ == "__main__":
    main()
