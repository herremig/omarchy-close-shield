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

// ---- Skipped apps -------------------------------------------------------
// Apps whose windows close without asking, saved as a JSON array of window
// classes (Wayland app ids). The file is the user's, so it is bounded and
// cleaned on every read.

var maxSkipped = 200
var maxAppIdLength = 200

function cleanAppId(appId) {
  var id = String(appId === undefined || appId === null ? "" : appId).trim()
  if (!id || id.length > maxAppIdLength || /[\u0000-\u001f\u007f]/.test(id)) return ""
  return id
}

function cleanSkipList(list) {
  var out = []
  if (!Array.isArray(list)) return out
  for (var i = 0; i < list.length && out.length < maxSkipped; i++) {
    var id = cleanAppId(list[i])
    if (id && out.indexOf(id) < 0) out.push(id)
  }
  return out
}

function parseSkipList(text) {
  try {
    return cleanSkipList(JSON.parse(String(text || "")))
  } catch (e) {
    return []
  }
}

function isSkipped(list, appId) {
  var id = cleanAppId(appId)
  return !!id && cleanSkipList(list).indexOf(id) >= 0
}

function withSkipped(list, appId) {
  var out = cleanSkipList(list)
  var id = cleanAppId(appId)
  if (id && out.indexOf(id) < 0 && out.length < maxSkipped) out.push(id)
  return out
}

function withoutSkipped(list, appId) {
  var id = cleanAppId(appId)
  return cleanSkipList(list).filter(function(item) { return item !== id })
}

// ---- The window's monitor ----------------------------------------------

// The dispatch that moves focus to a monitor, so the card opens there, or ""
// if the name is not a plain monitor name.
function focusMonitorDispatch(name) {
  var value = String(name || "")
  if (!/^[A-Za-z0-9._-]{1,64}$/.test(value)) return ""
  return "hl.dsp.focus({ monitor = \"" + value + "\" })"
}

// ---- What else would close ---------------------------------------------

var terminals = ["alacritty", "ghostty", "kitty", "foot", "footclient", "wezterm-gui",
  "konsole", "xterm", "uxterm", "urxvt", "st", "gnome-terminal-server", "ptyxis", "ptyxis-agent", "rio"]
var shells = ["bash", "zsh", "fish", "sh", "dash", "nu", "ksh", "tcsh", "csh", "xonsh", "elvish", "login"]
// Closing the window stops only their client; the session goes on.
var multiplexers = ["tmux", "zellij", "screen", "abduco", "dtach"]
// For these the script they run names the program better than they do.
var interpreters = ["node", "python", "python3", "ruby", "perl", "bun", "deno", "php", "java", "lua", "luajit"]
var maxCommands = 4
var maxCommandLength = 32

function baseName(path) {
  var value = String(path || "")
  return value.slice(value.lastIndexOf("/") + 1)
}

// "/usr/bin/node /usr/bin/npm run dev" -> "npm", "-bash" -> "bash".
function commandName(args) {
  var parts = String(args || "").trim().split(/\s+/)
  var name = baseName(parts[0]).replace(/^-/, "").replace(/:$/, "")
  if (/^python\d/.test(name)) name = "python3"
  if (interpreters.indexOf(name) >= 0) {
    for (var i = 1; i < parts.length; i++) {
      if (parts[i].charAt(0) === "-") continue
      var script = baseName(parts[i])
      if (script) name = script
      break
    }
  }
  if (name.length > maxCommandLength) name = name.slice(0, maxCommandLength - 1) + "…"
  return name
}

// `ps -eo pid=,ppid=,args=` -> { children: { ppid: [pid] }, name: { pid: name } }
function parseProcesses(text) {
  var table = { children: {}, name: {} }
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var match = /^\s*(\d+)\s+(\d+)\s+(.*)$/.exec(lines[i])
    if (!match) continue
    table.name[match[1]] = commandName(match[3])
    if (!table.children[match[2]]) table.children[match[2]] = []
    table.children[match[2]].push(match[1])
  }
  return table
}

// The programs a terminal window is running, found by walking down from the
// terminal through its shells. A program's own children are its business,
// so the walk stops at each program. Other apps' helpers are not listed.
function runningCommands(table, rootPid) {
  var root = String(rootPid || "")
  if (!root || terminals.indexOf(table.name[root]) < 0) return []
  var found = []
  var queue = [root]
  var seen = {}
  while (queue.length > 0 && found.length < 64) {
    var pid = queue.shift()
    if (seen[pid]) continue
    seen[pid] = true
    var children = table.children[pid] || []
    for (var i = 0; i < children.length; i++) {
      var name = table.name[children[i]]
      if (!name) continue
      if (shells.indexOf(name) >= 0) queue.push(children[i])
      else if (multiplexers.indexOf(name) < 0 && terminals.indexOf(name) < 0 && found.indexOf(name) < 0) found.push(name)
    }
  }
  return found
}

// What closing the window at `address` takes with it, from `hyprctl clients
// -j` and `ps -eo pid=,ppid=,args=`. When the app runs all its windows from
// one process the programs can't be told apart by window, so only the count
// of windows that stay open is given.
function closeImpact(clientsJson, psText, address) {
  var impact = { otherWindows: 0, commands: [], moreCommands: 0 }
  var target = normalizedAddress(address)
  var clients = []
  try { clients = JSON.parse(String(clientsJson || "[]")) } catch (e) { clients = [] }
  if (!Array.isArray(clients) || !target) return impact

  var pid = 0
  for (var i = 0; i < clients.length; i++) {
    if (clients[i] && normalizedAddress(clients[i].address) === target) pid = Number(clients[i].pid) || 0
  }
  if (pid <= 0) return impact
  for (var j = 0; j < clients.length; j++) {
    if (clients[j] && Number(clients[j].pid) === pid && normalizedAddress(clients[j].address) !== target)
      impact.otherWindows++
  }
  if (impact.otherWindows > 0) return impact

  var commands = runningCommands(parseProcesses(psText), pid)
  impact.commands = commands.slice(0, maxCommands)
  impact.moreCommands = Math.max(0, commands.length - maxCommands)
  return impact
}
