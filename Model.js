.pragma library

// Longest window name shown in the question before it is cut short.
var maxNameLength = 80

// The name the question uses for a window: its title, else its app id.
// Whitespace is collapsed so a title with newlines stays on one line.
function windowName(title, appId) {
  var name = String(title || "").replace(/\s+/g, " ").trim()
  if (!name) name = String(appId || "").trim()
  if (name.length > maxNameLength) name = name.slice(0, maxNameLength - 1).trim() + "…"
  return name
}

// Hyprland's address in the form its dispatchers take, or "" if it is not one.
function normalizedAddress(address) {
  var value = String(address || "").trim()
  if (value && value.indexOf("0x") !== 0) value = "0x" + value
  return /^0x[0-9a-f]+$/i.test(value) ? value : ""
}

// The Hyprland (Lua) dispatch that closes exactly that window.
function closeDispatch(address) {
  var value = normalizedAddress(address)
  if (!value) return ""
  return "hl.dsp.window.close({ window = \"address:" + value + "\" })"
}

// What the card shows: the app's name as the heading, and the window's title
// under it unless it only repeats the name.
function labels(title, entryName, appId) {
  var app = windowName(entryName, "") || appName(appId)
  var shownTitle = windowName(title, "")
  if (shownTitle && app && shownTitle.toLowerCase() === app.toLowerCase()) shownTitle = ""
  if (!app) { app = shownTitle; shownTitle = "" }
  return { app: app, title: shownTitle }
}

// A readable name from a bare app id: "org.omarchy.agent" -> "Agent",
// "chrome-gmail.com__-Default" stays as it is apart from its case.
function appName(appId) {
  var id = String(appId || "").trim()
  if (/^[a-z0-9-]+(\.[a-z0-9-]+){2,}$/i.test(id)) id = id.slice(id.lastIndexOf(".") + 1)
  id = id.replace(/[-_]+/g, " ").trim()
  if (!id) return ""
  return windowName(id.charAt(0).toUpperCase() + id.slice(1), "")
}

// The guarded key that summoned the question, from the summon's payload
// ('{"key":"Q"}'); a single letter, "W" when none or anything else is given.
function summonKey(payloadJson) {
  var key = ""
  try {
    var payload = typeof payloadJson === "string" ? JSON.parse(payloadJson || "{}") : payloadJson
    key = payload && payload.key ? String(payload.key) : ""
  } catch (e) {
    key = ""
  }
  key = key.trim().toUpperCase()
  return /^[A-Z]$/.test(key) ? key : "W"
}
