/* Bluetooth Battery - pure helpers. ES5-compatible, no imports. */

var MAC_RE = /^([0-9a-f]{2}:){5}[0-9a-f]{2}$/;
var UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
var HEX32_RE = /^[0-9a-f]{32}$/i;
var CTRL_RE = /[\u0000-\u001f\u007f]/g;
var SERIAL_RE = /^[0-9A-Za-z_-]+$/;
var MODEL_TOKEN_RE = /^(wh-?1000xm\d|wf-?1000xm\d|wh-?ch\d|mdr-?[a-z0-9]+|airpods ?(max|pro)?|freebuds ?[a-z0-9]*|galaxy buds[0-9]?|pixel buds.*|soundcore [a-z0-9]+|jbl [a-z0-9]+)$/i;

function isFiniteNumber(value) {
  return typeof value === "number" && isFinite(value);
}

function cleanName(value) {
  return cleanText(value, 64);
}

function cleanText(value, max) {
  return String(value == null ? "" : value)
    .replace(CTRL_RE, "")
    .trim()
    .slice(0, max);
}

function textField(value, max) {
  if (typeof value !== "string" && typeof value !== "number") return "";
  return cleanText(value, max);
}

function intField(value, fallback) {
  if (typeof value === "number" && isFinite(value) && value === Math.floor(value)) {
    return value;
  }
  if (typeof value === "string" && /^-?\d+$/.test(value)) {
    return parseInt(value, 10);
  }
  return fallback;
}

function normalizeAddress(value) {
  var address = String(value == null ? "" : value).trim().toLowerCase();
  return MAC_RE.test(address) ? address : "";
}

function hasHumanName(name) {
  var text = String(name == null ? "" : name).trim();
  if (!text) return false;
  if (UUID_RE.test(text)) return false;
  if (HEX32_RE.test(text)) return false;
  if (MAC_RE.test(text.toLowerCase())) return false;
  return true;
}

function displayName(device) {
  var raw = String((device && (device.name || device.deviceName)) || "");
  return cleanName(raw);
}

function shortAddress(address) {
  var mac = normalizeAddress(address);
  if (!mac) return "";
  var octets = mac.split(":");
  return (octets[4] + ":" + octets[5]).toUpperCase();
}

function isSerialLike(text) {
  var value = String(text == null ? "" : text).trim();
  if (value.length < 12) return false;
  if (/\s/.test(value)) return false;
  if (!SERIAL_RE.test(value)) return false;
  if (!/\d/.test(value)) return false;
  if (!/[A-Za-z]/.test(value)) return false;
  if (MODEL_TOKEN_RE.test(value)) return false;
  return true;
}

function friendlyName(device) {
  var raw = displayName(device);
  if (!hasHumanName(raw)) return "";
  var mac = normalizeAddress(device && device.address);
  var suffix = mac ? mac.replace(/:/g, "").slice(-6) : "";
  var m = raw.match(/^(.*?)[-_ ]([0-9a-f]{4,6})$/i);
  if (m && suffix && m[2].toLowerCase() === suffix) raw = m[1].trim();
  raw = raw.replace(/[_-]+/g, " ").replace(/\s+/g, " ").trim();
  if (isSerialLike(raw)) return "";
  return cleanText(raw, 64);
}

function deviceCategory(device) {
  var icon = String((device && device.icon) || "").toLowerCase();
  var name = String((device && (device.deviceName || device.name)) || "").toLowerCase();

  if (name.indexOf("airpods max") !== -1 || name.indexOf("airpodsmax") !== -1) return "headphones";
  if (/(^|\s)mic($|\s)|microphone|mic mini/i.test(name)) return "microphone";
  if (/airpods|buds|earbud|freebuds/.test(name)) return "earbuds";
  if (icon === "audio-earbuds") return "earbuds";
  if (icon === "input-mouse") return "mouse";
  if (icon === "input-keyboard") return "keyboard";
  if (icon === "phone") return "phone";
  if (icon === "audio-speakers" || icon === "audio-card") return "speaker";
  if (icon === "input-gaming") return "gamepad";
  if (icon === "watch") return "watch";
  if (icon === "audio-headphones" || icon === "audio-headset") return "headphones";

  if (name.indexOf("mouse") !== -1 || name.indexOf("rat\u00f3n") !== -1 || name.indexOf("raton") !== -1) return "mouse";
  if (name.indexOf("keyboard") !== -1 || name.indexOf("teclado") !== -1) return "keyboard";
  if (/controller|gamepad/.test(name) || name.indexOf("mando") !== -1) return "gamepad";
  if (name.indexOf("watch") !== -1 || name.indexOf("reloj") !== -1) return "watch";
  if (name.indexOf("speaker") !== -1 || name.indexOf("altavoz") !== -1) return "speaker";
  if (/phone/.test(name) || name.indexOf("tel\u00e9fono") !== -1 || name.indexOf("telefono") !== -1) return "phone";
  if (name.indexOf("tv") !== -1 || name.indexOf("television") !== -1) return "tv";

  return "other";
}

function deviceIcon(device) {
  var icon = String((device && device.icon) || "").toLowerCase();
  var name = String((device && (device.deviceName || device.name)) || "").toLowerCase();
  var category = deviceCategory(device);

  if (icon === "computer") return "\udb80\udf22";

  if (category === "headphones") {
    if (icon === "audio-headset" && !/airpods max|max/.test(name)) return "\udb80\udece";
    return "\udb80\udecb";
  }
  if (category === "earbuds") return "\udb86\udc4f";
  if (category === "microphone") return "\udb80\udf6c";
  if (category === "mouse") return "\udb80\udf7d";
  if (category === "keyboard") return "\udb80\udf0c";
  if (category === "phone") return "\udb80\udd1c";
  if (category === "speaker") return "\udb81\udcc3";
  if (category === "gamepad") return "\udb80\ude96";
  if (category === "watch") return "\udb81\udd89";
  if (category === "tv") return "\udb81\udd02";

  return "\udb80\udcaf";
}

function batteryGlyph(percent) {
  var p = Number(percent);
  if (!isFiniteNumber(p) || p < 0) return "\udb80\udc83";
  if (p <= 10) return "\udb80\udc7a";
  if (p <= 20) return "\udb80\udc7b";
  if (p <= 30) return "\udb80\udc7c";
  if (p <= 40) return "\udb80\udc7d";
  if (p <= 50) return "\udb80\udc7e";
  if (p <= 60) return "\udb80\udc7f";
  if (p <= 70) return "\udb80\udc80";
  if (p <= 80) return "\udb80\udc81";
  if (p <= 90) return "\udb80\udc82";
  return "\udb80\udc79";
}

function batteryTone(percent) {
  var p = Number(percent);
  if (!isFiniteNumber(p) || p < 0) return "unknown";
  if (p < 20) return "low";
  if (p < 50) return "warn";
  return "ok";
}

function durationParts(totalSeconds) {
  var seconds = Number(totalSeconds);
  if (!isFiniteNumber(seconds) || seconds < 0) {
    return { hours: 0, minutes: 0 };
  }
  seconds = Math.floor(seconds);
  return {
    hours: Math.floor(seconds / 3600),
    minutes: Math.floor((seconds % 3600) / 60)
  };
}

function relativeBucket(totalSeconds) {
  var seconds = Number(totalSeconds);
  if (!isFiniteNumber(seconds)) return "date";
  if (seconds < 60) return "now";
  if (seconds < 3600) return "minutes";
  if (seconds < 86400) return "hours";
  if (seconds < 604800) return "days";
  return "date";
}

function validBattery(value) {
  return isFiniteNumber(value) && value === Math.floor(value) && value >= 0 && value <= 100;
}

function parseHistory(rawText) {
  var empty = { version: 1, devices: {} };
  var parsed;
  try {
    parsed = JSON.parse(rawText);
  } catch (error) {
    return empty;
  }
  if (!parsed || typeof parsed !== "object" || parsed.version !== 1) return empty;
  if (!parsed.devices || typeof parsed.devices !== "object") return empty;

  var devices = {};
  var keys = Object.keys(parsed.devices);
  for (var i = 0; i < keys.length; i++) {
    var address = normalizeAddress(keys[i]);
    if (!address) continue;
    var entry = parsed.devices[keys[i]];
    if (!entry || typeof entry !== "object") continue;
    if (!isFiniteNumber(entry.t) || entry.t <= 0 || entry.t !== Math.floor(entry.t)) continue;
    if (typeof entry.n !== "string") continue;
    var battery = entry.b;
    if (battery === undefined) {
      battery = -1;
    } else if (battery !== -1 && !validBattery(battery)) {
      continue;
    }
    var charging = (entry.c === 1) ? 1 : 0;
    var sampledAt = (isFiniteNumber(entry.u) && entry.u > 0 && entry.u === Math.floor(entry.u)) ? entry.u : 0;
    devices[address] = {
      t: entry.t,
      n: cleanName(entry.n),
      b: battery,
      c: charging,
      u: sampledAt
    };
  }
  return { version: 1, devices: devices };
}

function serializeEntry(entry) {
  return {
    t: entry.t,
    n: entry.n,
    b: entry.b,
    c: (entry.c === 1) ? 1 : 0,
    u: (isFiniteNumber(entry.u) && entry.u > 0 && entry.u === Math.floor(entry.u)) ? entry.u : 0
  };
}

function serializeHistory(history) {
  var devices = (history && history.devices && typeof history.devices === "object") ? history.devices : {};
  var out = {};
  var keys = Object.keys(devices);
  for (var i = 0; i < keys.length; i++) {
    var entry = devices[keys[i]];
    out[keys[i]] = (entry && typeof entry === "object") ? serializeEntry(entry) : entry;
  }
  return JSON.stringify({ version: 1, devices: out });
}

function cloneEntry(entry) {
  var out = {
    t: entry.t,
    n: entry.n,
    b: entry.b
  };
  if (entry.c !== undefined && entry.c !== null) out.c = entry.c;
  if (entry.u !== undefined && entry.u !== null) out.u = entry.u;
  return out;
}

function entrySampledAt(entry) {
  return (entry && isFiniteNumber(entry.u) && entry.u > 0) ? entry.u : 0;
}

function fillKnown(chosen, other) {
  var out = cloneEntry(chosen);
  if ((out.b === undefined || out.b === null) && other.b !== undefined && other.b !== null) {
    out.b = other.b;
  }
  if ((out.c === undefined || out.c === null) && other.c !== undefined && other.c !== null) {
    out.c = other.c;
  }
  if ((out.u === undefined || out.u === null) && other.u !== undefined && other.u !== null) {
    out.u = other.u;
  }
  return out;
}

function mergeHistory(a, b) {
  var out = { version: 1, devices: {} };
  var sources = [a, b];
  for (var s = 0; s < sources.length; s++) {
    var devices = (sources[s] && sources[s].devices) ? sources[s].devices : {};
    var keys = Object.keys(devices);
    for (var i = 0; i < keys.length; i++) {
      var address = normalizeAddress(keys[i]);
      if (!address) continue;
      var entry = devices[keys[i]];
      if (!entry || typeof entry !== "object") continue;
      var existing = out.devices[address];
      if (!existing) {
        out.devices[address] = cloneEntry(entry);
        continue;
      }
      if (entry.t > existing.t) {
        out.devices[address] = fillKnown(entry, existing);
      } else if (entry.t === existing.t) {
        if (entrySampledAt(entry) >= entrySampledAt(existing)) {
          out.devices[address] = fillKnown(entry, existing);
        } else {
          out.devices[address] = fillKnown(existing, entry);
        }
      } else {
        out.devices[address] = fillKnown(existing, entry);
      }
    }
  }
  return out;
}

function pruneHistory(history, max) {
  var limit = Number(max);
  if (!isFiniteNumber(limit) || limit < 0) limit = 50;
  limit = Math.floor(limit);

  var devices = (history && history.devices) ? history.devices : {};
  var entries = [];
  var keys = Object.keys(devices);
  for (var i = 0; i < keys.length; i++) {
    var address = normalizeAddress(keys[i]);
    if (!address) continue;
    var entry = devices[keys[i]];
    if (!entry || typeof entry !== "object") continue;
    entries.push({ address: address, entry: entry });
  }
  entries.sort(function (x, y) {
    return (Number(y.entry.t) || 0) - (Number(x.entry.t) || 0);
  });
  entries = entries.slice(0, limit);

  var out = {};
  for (var j = 0; j < entries.length; j++) {
    out[entries[j].address] = cloneEntry(entries[j].entry);
  }
  return { version: 1, devices: out };
}

function copyDevices(history) {
  var out = {};
  var devices = (history && history.devices) ? history.devices : {};
  var keys = Object.keys(devices);
  for (var i = 0; i < keys.length; i++) {
    var address = normalizeAddress(keys[i]);
    if (!address) continue;
    var entry = devices[keys[i]];
    if (!entry || typeof entry !== "object") continue;
    out[address] = cloneEntry(entry);
  }
  return out;
}

function touchHistory(history, address, name, epochSeconds, batteryPercent) {
  var devices = copyDevices(history);
  var mac = normalizeAddress(address);
  if (!mac) return { version: 1, devices: devices };

  var entry = devices[mac] || { t: 0, n: "", b: -1 };
  if (isFiniteNumber(epochSeconds) && epochSeconds > 0) {
    entry.t = epochSeconds;
  }
  if (name !== undefined && name !== null) {
    entry.n = cleanName(name);
  }
  if (validBattery(batteryPercent)) {
    entry.b = batteryPercent;
  }
  devices[mac] = entry;
  return { version: 1, devices: devices };
}

function touchBattery(history, address, batteryPercent) {
  var devices = copyDevices(history);
  var mac = normalizeAddress(address);
  if (!mac || !devices[mac]) return { version: 1, devices: devices };
  if (validBattery(batteryPercent)) {
    devices[mac].b = batteryPercent;
  }
  return { version: 1, devices: devices };
}

function sampleBattery(history, address, percent, epochSeconds) {
  var devices = copyDevices(history);
  var mac = normalizeAddress(address);
  if (!mac) return { version: 1, devices: devices };

  var entry = devices[mac];
  if (!entry) {
    entry = { t: 0, n: "", b: -1, c: 0, u: 0 };
    devices[mac] = entry;
  }

  if (validBattery(percent)) {
    var old = entry.b;
    if (old >= 0 && percent > old) {
      entry.c = 1;
    } else if (old >= 0 && percent < old) {
      entry.c = 0;
    }
    entry.b = percent;
    if (isFiniteNumber(epochSeconds) && epochSeconds > 0) {
      entry.u = epochSeconds;
    }
  }
  return { version: 1, devices: devices };
}

function isCharging(entry, nowSeconds, ttlSeconds) {
  if (!entry || entry.c !== 1) return false;
  if (!(entry.u > 0)) return false;
  var elapsed = nowSeconds - entry.u;
  if (!(elapsed >= 0)) return false;
  return elapsed < (ttlSeconds || 900);
}

function defaultPods() {
  return {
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
  };
}

function podFrom(value, withInEar) {
  var pod = { level: -1, charging: false };
  if (withInEar) pod.inEar = false;
  if (!value || typeof value !== "object") return pod;
  if (value.available !== true) return pod;
  if (validBattery(value.level)) pod.level = value.level;
  pod.charging = value.charging === true;
  if (withInEar) pod.inEar = value.in_ear === true;
  return pod;
}

function parseLibrePods(rawText) {
  var out = defaultPods();
  var data = rawText;
  if (typeof rawText === "string") {
    try {
      data = JSON.parse(rawText);
    } catch (error) {
      return out;
    }
  }
  if (!data || typeof data !== "object" || Object.prototype.toString.call(data) === "[object Array]") {
    return out;
  }
  if (!Object.prototype.hasOwnProperty.call(data, "schema_version")) return out;
  if (data.schema_version === undefined || data.schema_version === null) return out;

  out.ok = true;
  out.connected = data.connected === true;
  out.deviceName = cleanName(data.device_name);
  out.modelName = textField(data.model_name, 64);
  out.modelNumber = textField(data.model_number, 32);
  out.isProSeries = data.is_pro_series === true;
  out.isHeadset = data.is_headset === true;
  out.noiseMode = intField(data.noise_mode, -1);
  out.adaptiveNoiseLevel = intField(data.adaptive_noise_level, 0);
  out.lidState = intField(data.lid_state, 2);
  out.supportsNoiseControl = data.supports_noise_control === true;
  out.headset = podFrom(data.headset, false);
  out.left = podFrom(data.left, true);
  out.right = podFrom(data.right, true);
  out.caseBattery = podFrom(data.case, false);
  return out;
}

function deviceRank(device) {
  if (device && device.connected) return 3;
  if (device && (device.paired || device.bonded || device.trusted)) return 2;
  return 1;
}

function sortByName(list) {
  list.sort(function (a, b) {
    var left = displayName(a).toLowerCase();
    var right = displayName(b).toLowerCase();
    if (left < right) return -1;
    if (left > right) return 1;
    return 0;
  });
  return list;
}

function dedupeDevices(list) {
  var input = list && typeof list.length === "number" ? list : [];
  var seen = {};
  var unique = [];
  for (var i = 0; i < input.length; i++) {
    var device = input[i];
    if (!device || typeof device !== "object") continue;
    var mac = normalizeAddress(device.address || device.mac);
    var key = mac || ("\u0000" + i);
    if (Object.prototype.hasOwnProperty.call(seen, key)) {
      var index = seen[key];
      if (deviceRank(device) > deviceRank(unique[index])) {
        unique[index] = device;
      }
    } else {
      seen[key] = unique.length;
      unique.push(device);
    }
  }

  var result = { connected: [], known: [], discovered: [] };
  for (var j = 0; j < unique.length; j++) {
    var item = unique[j];
    if (item.connected) {
      result.connected.push(item);
    } else if (item.paired || item.bonded || item.trusted) {
      result.known.push(item);
    } else {
      result.discovered.push(item);
    }
  }
  sortByName(result.connected);
  sortByName(result.known);
  sortByName(result.discovered);
  return result;
}

function lowestBattery(list) {
  var input = list && typeof list.length === "number" ? list : [];
  var best = null;
  for (var i = 0; i < input.length; i++) {
    var device = input[i];
    if (!device || !device.connected || !device.batteryAvailable) continue;
    if (!isFiniteNumber(device.battery)) continue;
    if (!best || device.battery < best.battery) {
      best = device;
    }
  }
  return best;
}

if (typeof module !== "undefined") module.exports = { normalizeAddress, shortAddress, isSerialLike, friendlyName, hasHumanName, displayName, deviceCategory, deviceIcon, batteryGlyph, batteryTone, durationParts, relativeBucket, parseHistory, serializeHistory, mergeHistory, pruneHistory, touchHistory, touchBattery, sampleBattery, isCharging, parseLibrePods, defaultPods, dedupeDevices, lowestBattery };
