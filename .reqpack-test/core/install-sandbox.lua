return {
  name = "am install package with sandbox",
  request = {
    action = "install",
    system = "am",
    packages = {
      { name = "firefox", flags = { "sandbox" } }
    },
  },
  fixtureRoot = "../fixtures-install-sandbox",
  fixtureDirs = {
    "home/Applications",
  },
  fixtureFiles = {
    {
      path = "config/appman/appman-config",
      content = "${fixtureRoot}/home/Applications\n",
    },
  },
  environment = {
    HOME = "${fixtureRoot}/home",
    XDG_BIN_HOME = "${fixtureRoot}/bin",
    XDG_CACHE_HOME = "${fixtureRoot}/cache",
    XDG_CONFIG_HOME = "${fixtureRoot}/config",
    XDG_DATA_HOME = "${fixtureRoot}/data",
  },
  fakeExec = {
    {
      match = "printf '%s\\n%s\\n' \"${HOME:-.}\" \"${XDG_CACHE_HOME:-${HOME:-.}/.cache}/reqpack\"",
      exitCode = 0,
      stdout = "${fixtureRoot}/home\n${fixtureRoot}/cache/reqpack\n",
      stderr = "",
      success = true,
    },
    {
      match = "test -f '${fixtureRoot}/home/.config/appman/appman-config' >/dev/null 2>&1",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "command -v 'appman' >/dev/null 2>&1",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "command -v 'aisap' >/dev/null 2>&1",
      exitCode = 1,
      stdout = "",
      stderr = "",
      success = false,
    },
    {
      match = "command -v 'sas' >/dev/null 2>&1",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "printf 'n\\n' | NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C SHELL=/bin/sh XDG_CONFIG_HOME='${fixtureRoot}/home/.config' XDG_CACHE_HOME='${fixtureRoot}/home/.cache' XDG_DATA_HOME='${fixtureRoot}/home/.local/share' HOME='${fixtureRoot}/home' 'appman' -i --sandbox 'firefox'",
      exitCode = 0,
      stdout = "Installed firefox in sandbox\n",
      stderr = "",
      success = true,
    },
  },
  expect = {
    success = true,
    commands = {
      "command -v 'aisap' >/dev/null 2>&1",
      "command -v 'sas' >/dev/null 2>&1",
      "printf '%s\\n%s\\n' \"${HOME:-.}\" \"${XDG_CACHE_HOME:-${HOME:-.}/.cache}/reqpack\"",
      "test -f '${fixtureRoot}/home/.config/appman/appman-config' >/dev/null 2>&1",
      "command -v 'appman' >/dev/null 2>&1",
      "printf 'n\\n' | NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C SHELL=/bin/sh XDG_CONFIG_HOME='${fixtureRoot}/home/.config' XDG_CACHE_HOME='${fixtureRoot}/home/.cache' XDG_DATA_HOME='${fixtureRoot}/home/.local/share' HOME='${fixtureRoot}/home' 'appman' -i --sandbox 'firefox'",
    },
    events = { "installed", "success" },
    eventPayloads = {
      success = "ok",
    },
  },
}
