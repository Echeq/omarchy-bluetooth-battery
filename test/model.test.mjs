import test from "node:test";
import assert from "node:assert/strict";
import { createRequire } from "node:module";

const require = createRequire(import.meta.url);
const {
  normalizeAddress,
  shortAddress,
  isSerialLike,
  friendlyName,
  hasHumanName,
  displayName,
  deviceCategory,
  deviceIcon,
  batteryGlyph,
  batteryTone,
  durationParts,
  relativeBucket,
  parseHistory,
  serializeHistory,
  mergeHistory,
  pruneHistory,
  touchHistory,
  touchBattery,
  sampleBattery,
  isCharging,
  parseLibrePods,
  defaultPods,
  dedupeDevices,
  lowestBattery
} = require("../Model.js");

const MAC_A = "aa:bb:cc:dd:ee:01";
const MAC_B = "aa:bb:cc:dd:ee:02";
const MAC_C = "aa:bb:cc:dd:ee:03";

test("normalizeAddress trims, lowercases and validates MAC format", () => {
  assert.equal(normalizeAddress(" AA:BB:CC:DD:EE:FF "), "aa:bb:cc:dd:ee:ff");
  assert.equal(normalizeAddress("aa-bb-cc-dd-ee-ff"), "");
  assert.equal(normalizeAddress("nope"), "");
  assert.equal(normalizeAddress(null), "");
});

test("hasHumanName rejects empty names, UUIDs and MAC addresses", () => {
  assert.equal(hasHumanName("Sony WH-1000XM4"), true);
  assert.equal(hasHumanName(""), false);
  assert.equal(hasHumanName("12345678-1234-1234-1234-123456789abc"), false);
  assert.equal(hasHumanName("0123456789abcdef0123456789abcdef"), false);
  assert.equal(hasHumanName("AA:BB:CC:DD:EE:FF"), false);
});

test("displayName strips control characters and caps at 64 chars", () => {
  assert.equal(displayName({ deviceName: "  Buds\u0007 Pro  " }), "Buds Pro");
  assert.equal(displayName({ name: "x".repeat(100) }).length, 64);
  assert.equal(displayName(null), "");
});

test("displayName prefers the user alias over the hardware name", () => {
  assert.equal(displayName({ name: "Mis AirPods", deviceName: "AirPods Max" }), "Mis AirPods");
  assert.equal(displayName({ deviceName: "AirPods Max" }), "AirPods Max");
});

test("deviceIcon maps BlueZ icon strings and name hints", () => {
  assert.equal(deviceIcon({ icon: "audio-headset" }), "󰋎");
  assert.equal(deviceIcon({ icon: "audio-headphones" }), "󰋋");
  assert.equal(deviceIcon({ icon: "audio-earbuds" }), "󱡏");
  assert.equal(deviceIcon({ icon: "input-mouse" }), "󰍽");
  assert.equal(deviceIcon({ icon: "input-keyboard" }), "󰌌");
  assert.equal(deviceIcon({ icon: "phone" }), "󰄜");
  assert.equal(deviceIcon({ icon: "watch" }), "󰖉");
  assert.equal(deviceIcon({ name: "Galaxy Buds2" }), "󱡏");
  assert.equal(deviceIcon({ name: "Living Room TV" }), "󰔂");
  assert.equal(deviceIcon({}), "󰂯");
});

test("deviceCategory classifies names and BlueZ icons", () => {
  assert.equal(deviceCategory({ deviceName: "AirPods Max", icon: "audio-headset" }), "headphones");
  assert.equal(deviceCategory({ deviceName: "AirPods Pro" }), "earbuds");
  assert.equal(deviceCategory({ deviceName: "Huawei FreeBuds 5i" }), "earbuds");
  assert.equal(deviceCategory({ icon: "input-mouse" }), "mouse");
  assert.equal(deviceCategory({ icon: "input-keyboard" }), "keyboard");
  assert.equal(deviceCategory({ icon: "audio-headphones" }), "headphones");
  assert.equal(deviceCategory({ icon: "audio-speakers" }), "speaker");
  assert.equal(deviceCategory({ icon: "input-gaming" }), "gamepad");
  assert.equal(deviceCategory({ icon: "watch" }), "watch");
  assert.equal(deviceCategory({ name: "Ratón inalámbrico" }), "mouse");
  assert.equal(deviceCategory({ name: "Salón TV" }), "tv");
  assert.equal(deviceCategory({ name: "Mystery Blob" }), "other");
  assert.equal(deviceCategory({}), "other");
});

test("shortAddress returns the last two octets uppercased", () => {
  assert.equal(shortAddress("AA:BB:CC:DD:1A:2B"), "1A:2B");
  assert.equal(shortAddress("aa:bb:cc:dd:ee:ff"), "EE:FF");
  assert.equal(shortAddress("nope"), "");
  assert.equal(shortAddress(null), "");
});

test("isSerialLike flags long machine tokens only", () => {
  assert.equal(isSerialLike("23DAB2516J6007"), true);
  assert.equal(isSerialLike("WH1000XM5"), false);
  assert.equal(isSerialLike("DJI Mic Mini"), false);
  assert.equal(isSerialLike("123456789012"), false);
  assert.equal(isSerialLike("ABCDEFGHIJKL"), false);
});

test("friendlyName strips MAC suffixes, serials and empty names", () => {
  assert.equal(
    friendlyName({ deviceName: "DJI Mic Mini-DD1A2B", address: "AA:BB:CC:DD:1A:2B" }),
    "DJI Mic Mini"
  );
  assert.equal(friendlyName({ deviceName: "AirPods Max" }), "AirPods Max");
  assert.equal(friendlyName({ deviceName: "23DAB2516J6007" }), "");
  assert.equal(friendlyName({ deviceName: "AA:BB:CC:DD:1A:2B" }), "");
  assert.equal(friendlyName(null), "");
});

test("deviceCategory and deviceIcon map microphones", () => {
  assert.equal(deviceCategory({ deviceName: "DJI Mic Mini", icon: "audio-headset" }), "microphone");
  assert.equal(deviceIcon({ deviceName: "DJI Mic Mini", icon: "audio-headset" }), "󰍬");
  assert.equal(deviceCategory({ name: "USB Microphone" }), "microphone");
  assert.equal(deviceCategory({ name: "AirPods Max", icon: "audio-headset" }), "headphones");
  assert.equal(deviceCategory({ name: "Huawei FreeBuds 5i" }), "earbuds");
});

test("deviceIcon draws AirPods Max as over-ear headphones, not earbuds", () => {
  assert.equal(deviceIcon({ deviceName: "AirPods Max", icon: "audio-headset" }), "󰋋");
  assert.equal(deviceIcon({ name: "AirPods Pro" }), "󱡏");
  assert.equal(deviceIcon({ icon: "input-mouse" }), "󰍽");
  assert.equal(deviceIcon({ icon: "input-keyboard" }), "󰌌");
});

test("batteryGlyph and batteryTone follow the thresholds", () => {
  assert.equal(batteryGlyph(-1), "󰂃");
  assert.equal(batteryGlyph(0), "󰁺");
  assert.equal(batteryGlyph(10), "󰁺");
  assert.equal(batteryGlyph(11), "󰁻");
  assert.equal(batteryGlyph(50), "󰁾");
  assert.equal(batteryGlyph(91), "󰁹");

  assert.equal(batteryTone(-1), "unknown");
  assert.equal(batteryTone(19), "low");
  assert.equal(batteryTone(20), "warn");
  assert.equal(batteryTone(49), "warn");
  assert.equal(batteryTone(50), "ok");
});

test("durationParts and relativeBucket bucket elapsed seconds", () => {
  assert.deepEqual(durationParts(3720), { hours: 1, minutes: 2 });
  assert.deepEqual(durationParts(-5), { hours: 0, minutes: 0 });
  assert.deepEqual(durationParts("junk"), { hours: 0, minutes: 0 });

  assert.equal(relativeBucket(0), "now");
  assert.equal(relativeBucket(59), "now");
  assert.equal(relativeBucket(60), "minutes");
  assert.equal(relativeBucket(3600), "hours");
  assert.equal(relativeBucket(86400), "days");
  assert.equal(relativeBucket(604800), "date");
});

test("parseHistory never throws on junk and returns an empty history", () => {
  assert.deepEqual(parseHistory("not json"), { version: 1, devices: {} });
  assert.deepEqual(parseHistory("null"), { version: 1, devices: {} });
  assert.deepEqual(parseHistory(JSON.stringify({ version: 2, devices: {} })), { version: 1, devices: {} });
  assert.deepEqual(parseHistory(JSON.stringify({ version: 1, devices: "x" })), { version: 1, devices: {} });
});

test("parseHistory normalizes addresses, sanitizes names and drops invalid entries", () => {
  const parsed = parseHistory(JSON.stringify({
    version: 1,
    devices: {
      "AA:BB:CC:DD:EE:01": { t: 1700000000, n: "  Buds\u0007  ", b: 55 },
      "aa:bb:cc:dd:ee:02": { t: 1700000001, n: "x".repeat(100), b: -1 },
      "aa:bb:cc:dd:ee:03": { t: 0, n: "bad time", b: 10 },
      "aa:bb:cc:dd:ee:04": { t: 1700000002, n: "bad battery", b: 200 },
      "not-a-mac": { t: 1700000003, n: "bad address", b: 10 }
    }
  }));

  assert.deepEqual(Object.keys(parsed.devices).sort(), [MAC_A, MAC_B]);
  assert.equal(parsed.devices[MAC_A].n, "Buds");
  assert.equal(parsed.devices[MAC_A].b, 55);
  assert.equal(parsed.devices[MAC_B].n.length, 64);
});

test("serializeHistory emits version 1 and round-trips with parseHistory", () => {
  const history = { version: 1, devices: { [MAC_A]: { t: 1700000000, n: "Buds", b: 55, c: 0, u: 0 } } };
  const text = serializeHistory(history);
  assert.equal(JSON.parse(text).version, 1);
  assert.deepEqual(parseHistory(text), history);
});

test("mergeHistory keeps the newest entry per address and does not mutate inputs", () => {
  const a = { version: 1, devices: { [MAC_A]: { t: 100, n: "old", b: 10 } } };
  const b = { version: 1, devices: { [MAC_A]: { t: 200, n: "new", b: 20 } } };
  const merged = mergeHistory(a, b);

  assert.equal(merged.devices[MAC_A].t, 200);
  assert.equal(merged.devices[MAC_A].n, "new");
  assert.equal(merged.devices[MAC_A].b, 20);
  assert.equal(a.devices[MAC_A].n, "old");

  const tie = mergeHistory(a, { version: 1, devices: { [MAC_A]: { t: 100, n: "tie", b: 30 } } });
  assert.equal(tie.devices[MAC_A].n, "tie");
});

test("pruneHistory keeps the newest N entries and does not mutate the input", () => {
  const history = {
    version: 1,
    devices: {
      [MAC_A]: { t: 1, n: "a", b: -1 },
      [MAC_B]: { t: 3, n: "b", b: -1 },
      [MAC_C]: { t: 2, n: "c", b: -1 }
    }
  };
  const pruned = pruneHistory(history, 2);

  assert.deepEqual(Object.keys(pruned.devices).sort(), [MAC_B, MAC_C]);
  assert.equal(Object.keys(history.devices).length, 3);
});

test("touchHistory and touchBattery update copies without mutating the input", () => {
  const base = { version: 1, devices: {} };
  const touched = touchHistory(base, "AA:BB:CC:DD:EE:01", " Buds\u0007 ", 1234, 88);

  assert.equal(touched.devices[MAC_A].t, 1234);
  assert.equal(touched.devices[MAC_A].n, "Buds");
  assert.equal(touched.devices[MAC_A].b, 88);
  assert.deepEqual(base, { version: 1, devices: {} });

  const battery = touchBattery(touched, MAC_A, 10);
  assert.equal(battery.devices[MAC_A].b, 10);
  assert.equal(touched.devices[MAC_A].b, 88);

  const ignored = touchBattery(touched, MAC_A, 150);
  assert.equal(ignored.devices[MAC_A].b, 88);
});

test("dedupeDevices dedupes by address preferring connected over paired over unpaired", () => {
  const result = dedupeDevices([
    { address: MAC_B, name: "Zulu", paired: true },
    { address: MAC_A, name: "Alpha", connected: true },
    { address: MAC_A, name: "Alpha stale", paired: true },
    { address: MAC_A, name: "Alpha oldest" },
    { address: MAC_B, name: "Zulu connected", connected: true },
    { address: MAC_C, name: "Charlie" }
  ]);

  assert.equal(result.connected.length, 2);
  assert.equal(result.known.length, 0);
  assert.equal(result.discovered.length, 1);
  assert.equal(result.connected[0].name, "Alpha");
  assert.equal(result.connected[0].address, MAC_A);
  assert.equal(result.connected[1].name, "Zulu connected");
});

test("dedupeDevices keeps paired devices in known and sorts each bucket by display name", () => {
  const result = dedupeDevices([
    { address: MAC_C, name: "Charlie", paired: true },
    { address: MAC_B, name: "Bravo", bonded: true },
    { address: MAC_A, name: "Alpha" }
  ]);

  assert.deepEqual(result.known.map((d) => d.name), ["Bravo", "Charlie"]);
  assert.deepEqual(result.discovered.map((d) => d.name), ["Alpha"]);
  assert.deepEqual(result.connected, []);
});

test("lowestBattery returns the lowest connected device with a battery", () => {
  const list = [
    { address: MAC_A, connected: true, batteryAvailable: true, battery: 70 },
    { address: MAC_B, connected: true, batteryAvailable: true, battery: 25 },
    { address: MAC_C, connected: false, batteryAvailable: true, battery: 5 },
    { address: "aa:bb:cc:dd:ee:04", connected: true, batteryAvailable: false, battery: 1 }
  ];

  const lowest = lowestBattery(list);
  assert.equal(lowest.address, MAC_B);
  assert.equal(lowest.battery, 25);

  assert.equal(lowestBattery([{ address: MAC_A, connected: false, batteryAvailable: true, battery: 5 }]), null);
  assert.equal(lowestBattery([]), null);
});

test("parseHistory keeps valid c/u and defaults invalid c/u", () => {
  const parsed = parseHistory(JSON.stringify({
    version: 1,
    devices: {
      [MAC_A]: { t: 1700000000, n: "Buds", b: 50, c: 1, u: 1700000005 },
      [MAC_B]: { t: 1700000001, n: "Bad c", b: 50, c: 2, u: 1700000006 },
      [MAC_C]: { t: 1700000002, n: "Bad u", b: 50, c: "1", u: 1.5 }
    }
  }));

  assert.equal(parsed.devices[MAC_A].c, 1);
  assert.equal(parsed.devices[MAC_A].u, 1700000005);
  assert.equal(parsed.devices[MAC_B].c, 0);
  assert.equal(parsed.devices[MAC_B].u, 1700000006);
  assert.equal(parsed.devices[MAC_C].c, 0);
  assert.equal(parsed.devices[MAC_C].u, 0);

  const serialized = JSON.parse(serializeHistory(parsed));
  assert.equal(serialized.devices[MAC_A].c, 1);
  assert.equal(serialized.devices[MAC_A].u, 1700000005);
});

test("sampleBattery tracks rising, falling and equal samples without mutating", () => {
  const base = { version: 1, devices: { [MAC_A]: { t: 10, n: "Buds", b: 50, c: 0, u: 1000 } } };

  const rising = sampleBattery(base, MAC_A, 60, 2000);
  assert.equal(rising.devices[MAC_A].b, 60);
  assert.equal(rising.devices[MAC_A].c, 1);
  assert.equal(rising.devices[MAC_A].u, 2000);
  assert.deepEqual(base.devices[MAC_A], { t: 10, n: "Buds", b: 50, c: 0, u: 1000 });

  const falling = sampleBattery(rising, MAC_A, 40, 3000);
  assert.equal(falling.devices[MAC_A].b, 40);
  assert.equal(falling.devices[MAC_A].c, 0);
  assert.equal(falling.devices[MAC_A].u, 3000);

  const equal = sampleBattery(rising, MAC_A, 60, 2500);
  assert.equal(equal.devices[MAC_A].b, 60);
  assert.equal(equal.devices[MAC_A].c, 1);
  assert.equal(equal.devices[MAC_A].u, 2500);

  const created = sampleBattery({ version: 1, devices: {} }, MAC_B, 10, 500);
  assert.deepEqual(created.devices[MAC_B], { t: 0, n: "", b: 10, c: 0, u: 500 });

  const ignored = sampleBattery(base, MAC_A, 150, 4000);
  assert.equal(ignored.devices[MAC_A].b, 50);
  assert.equal(ignored.devices[MAC_A].u, 1000);
});

test("isCharging requires a fresh charging sample", () => {
  const fresh = { t: 1, n: "Buds", b: 60, c: 1, u: 1000 };
  assert.equal(isCharging(fresh, 1200), true);
  assert.equal(isCharging(fresh, 1899), true);
  assert.equal(isCharging(fresh, 1900), false);
  assert.equal(isCharging(fresh, 500), false);
  assert.equal(isCharging({ t: 1, n: "", b: 60, c: 0, u: 1000 }, 1100), false);
  assert.equal(isCharging({ t: 1, n: "", b: 60, c: 1, u: 0 }, 1100), false);
  assert.equal(isCharging(null, 1100), false);
  assert.equal(isCharging(fresh, 1100, 50), false);
});

test("touchBattery keeps c/u and touchHistory preserves or omits c/u", () => {
  const base = { version: 1, devices: { [MAC_A]: { t: 10, n: "Buds", b: 50, c: 1, u: 1000 } } };

  const battery = touchBattery(base, MAC_A, 20);
  assert.equal(battery.devices[MAC_A].b, 20);
  assert.equal(battery.devices[MAC_A].c, 1);
  assert.equal(battery.devices[MAC_A].u, 1000);
  assert.equal(base.devices[MAC_A].b, 50);

  const touched = touchHistory(base, MAC_A, "Renamed", 2000, 90);
  assert.equal(touched.devices[MAC_A].c, 1);
  assert.equal(touched.devices[MAC_A].u, 1000);

  const created = touchHistory({ version: 1, devices: {} }, MAC_B, "New", 3000, 40);
  assert.equal(Object.prototype.hasOwnProperty.call(created.devices[MAC_B], "c"), false);
  assert.equal(Object.prototype.hasOwnProperty.call(created.devices[MAC_B], "u"), false);
});

test("mergeHistory on equal t prefers the greater u and fills known c/u", () => {
  const a = { version: 1, devices: { [MAC_A]: { t: 100, n: "a", b: 10, c: 1, u: 500 } } };
  const b = { version: 1, devices: { [MAC_A]: { t: 100, n: "b", b: 20, c: 0, u: 600 } } };

  const merged = mergeHistory(a, b);
  assert.equal(merged.devices[MAC_A].u, 600);
  assert.equal(merged.devices[MAC_A].n, "b");
  assert.equal(merged.devices[MAC_A].b, 20);
  assert.equal(merged.devices[MAC_A].c, 0);
  assert.deepEqual(a.devices[MAC_A], { t: 100, n: "a", b: 10, c: 1, u: 500 });
  assert.deepEqual(b.devices[MAC_A], { t: 100, n: "b", b: 20, c: 0, u: 600 });

  const reverse = mergeHistory(b, a);
  assert.equal(reverse.devices[MAC_A].u, 600);
  assert.equal(reverse.devices[MAC_A].n, "b");

  const sparse = mergeHistory(
    { version: 1, devices: { [MAC_B]: { t: 100, n: "sparse", b: 10 } } },
    { version: 1, devices: { [MAC_B]: { t: 100, n: "known", b: 20, c: 1, u: 400 } } }
  );
  assert.equal(sparse.devices[MAC_B].c, 1);
  assert.equal(sparse.devices[MAC_B].u, 400);
});

test("parseLibrePods parses AirPods Max headset shape", () => {
  const pods = parseLibrePods(JSON.stringify({
    schema_version: 1,
    connected: true,
    device_name: "AirPods Max\u0001",
    is_headset: true,
    headset: { available: true, level: 85, charging: true },
    left: { available: false, level: 0, charging: false },
    right: { available: false, level: 0, charging: false }
  }));

  assert.equal(pods.ok, true);
  assert.equal(pods.connected, true);
  assert.equal(pods.deviceName, "AirPods Max");
  assert.equal(pods.isHeadset, true);
  assert.deepEqual(pods.headset, { level: 85, charging: true });
  assert.deepEqual(pods.left, { level: -1, charging: false, inEar: false });
  assert.deepEqual(pods.caseBattery, { level: -1, charging: false });
});

test("parseLibrePods parses AirPods Pro left/right/case shape", () => {
  const pods = parseLibrePods({
    schema_version: 3,
    connected: true,
    device_name: "AirPods Pro",
    is_headset: false,
    left: { available: true, level: 80, charging: true },
    right: { available: true, level: 70, charging: false },
    case: { available: true, level: 55, charging: true }
  });

  assert.equal(pods.ok, true);
  assert.equal(pods.connected, true);
  assert.equal(pods.isHeadset, false);
  assert.deepEqual(pods.left, { level: 80, charging: true, inEar: false });
  assert.deepEqual(pods.right, { level: 70, charging: false, inEar: false });
  assert.deepEqual(pods.caseBattery, { level: 55, charging: true });
});

test("parseLibrePods is safe on junk and rejects level 255", () => {
  const defaults = defaultPods();
  assert.deepEqual(parseLibrePods("not json"), defaults);
  assert.deepEqual(parseLibrePods("null"), defaults);
  assert.deepEqual(parseLibrePods(JSON.stringify({ connected: true })), defaults);
  assert.deepEqual(parseLibrePods(undefined), defaults);
  assert.equal(parseLibrePods(JSON.stringify({ schema_version: 1 })).ok, true);

  const outOfRange = parseLibrePods(JSON.stringify({
    schema_version: 1,
    left: { available: true, level: 255, charging: false },
    right: { available: true, level: 101, charging: false },
    case: { available: true, level: 50.5, charging: false }
  }));
  assert.equal(outOfRange.left.level, -1);
  assert.equal(outOfRange.right.level, -1);
  assert.equal(outOfRange.caseBattery.level, -1);

  const fresh = defaultPods();
  fresh.headset.level = 50;
  assert.equal(defaultPods().headset.level, -1);
});

test("defaultPods includes the extended model and sensing fields", () => {
  assert.deepEqual(defaultPods(), {
    ok: false,
    connected: false,
    deviceName: "",
    modelName: "",
    modelNumber: "",
    isProSeries: false,
    isHeadset: false,
    noiseMode: -1,
    adaptiveNoiseLevel: 0,
    lidState: 2,
    supportsNoiseControl: false,
    headset: { level: -1, charging: false },
    left: { level: -1, charging: false, inEar: false },
    right: { level: -1, charging: false, inEar: false },
    caseBattery: { level: -1, charging: false }
  });
});

test("parseLibrePods parses model metadata, noise and lid fields", () => {
  const pods = parseLibrePods(JSON.stringify({
    schema_version: 2,
    connected: true,
    device_name: "AirPods Max",
    model_name: "AirPods Max",
    model_number: "A2096",
    is_pro_series: true,
    is_headset: true,
    noise_mode: 2,
    adaptive_noise_level: 40,
    lid_state: 0,
    supports_noise_control: true,
    headset: { available: true, level: 85, charging: false }
  }));

  assert.equal(pods.modelName, "AirPods Max");
  assert.equal(pods.modelNumber, "A2096");
  assert.equal(pods.isProSeries, true);
  assert.equal(pods.noiseMode, 2);
  assert.equal(pods.adaptiveNoiseLevel, 40);
  assert.equal(pods.lidState, 0);
  assert.equal(pods.supportsNoiseControl, true);
  assert.deepEqual(pods.headset, { level: 85, charging: false });
  assert.deepEqual(pods.left, { level: -1, charging: false, inEar: false });
});

test("parseLibrePods parses in_ear for left and right buds", () => {
  const pods = parseLibrePods({
    schema_version: 3,
    connected: true,
    device_name: "AirPods Pro",
    is_pro_series: true,
    noise_mode: 3,
    lid_state: 1,
    left: { available: true, level: 80, charging: false, in_ear: true },
    right: { available: true, level: 70, charging: false, in_ear: false },
    case: { available: true, level: 55, charging: true, in_ear: true }
  });

  assert.equal(pods.left.inEar, true);
  assert.equal(pods.right.inEar, false);
  assert.deepEqual(pods.caseBattery, { level: 55, charging: true });
  assert.equal(pods.left.level, 80);
  assert.equal(pods.lidState, 1);
});

test("parseLibrePods defaults the extended fields on junk values", () => {
  const pods = parseLibrePods(JSON.stringify({
    schema_version: 1,
    connected: "yes",
    device_name: null,
    model_name: 12345,
    model_number: { nested: true },
    is_pro_series: 1,
    is_headset: "true",
    noise_mode: "junk",
    adaptive_noise_level: 2.5,
    lid_state: null,
    supports_noise_control: "true",
    left: { available: true, level: 50, charging: false, in_ear: "yes" },
    right: { available: true, level: 60, charging: true, in_ear: 1 }
  }));

  assert.equal(pods.ok, true);
  assert.equal(pods.connected, false);
  assert.equal(pods.deviceName, "");
  assert.equal(pods.modelName, "12345");
  assert.equal(pods.modelNumber, "");
  assert.equal(pods.isProSeries, false);
  assert.equal(pods.isHeadset, false);
  assert.equal(pods.noiseMode, -1);
  assert.equal(pods.adaptiveNoiseLevel, 0);
  assert.equal(pods.lidState, 2);
  assert.equal(pods.supportsNoiseControl, false);
  assert.equal(pods.left.inEar, false);
  assert.equal(pods.right.inEar, false);

  const empty = parseLibrePods(JSON.stringify({ schema_version: 1 }));
  assert.equal(empty.modelName, "");
  assert.equal(empty.modelNumber, "");
  assert.equal(empty.isProSeries, false);
  assert.equal(empty.noiseMode, -1);
  assert.equal(empty.adaptiveNoiseLevel, 0);
  assert.equal(empty.lidState, 2);
  assert.equal(empty.supportsNoiseControl, false);
  assert.deepEqual(empty.left, { level: -1, charging: false, inEar: false });
  assert.deepEqual(empty.right, { level: -1, charging: false, inEar: false });
});

test("parseLibrePods sanitizes model strings and caps their length", () => {
  const pods = parseLibrePods(JSON.stringify({
    schema_version: 1,
    model_name: "  Air\u0000Pods\u0007 Max  ",
    model_number: "  A\u001f2096\u007f  "
  }));

  assert.equal(pods.modelName, "AirPods Max");
  assert.equal(pods.modelNumber, "A2096");

  const long = parseLibrePods(JSON.stringify({
    schema_version: 1,
    model_name: "x".repeat(200),
    model_number: "y".repeat(100)
  }));

  assert.equal(long.modelName.length, 64);
  assert.equal(long.modelNumber.length, 32);
});
