return {
  name = "am list installed apps",
  request = {
    action = "list",
    system = "am",
  },
  fixtureRoot = "../fixtures-list",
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
      match = "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C SHELL=/bin/sh XDG_CONFIG_HOME='${fixtureRoot}/home/.config' XDG_CACHE_HOME='${fixtureRoot}/home/.cache' XDG_DATA_HOME='${fixtureRoot}/home/.local/share' HOME='${fixtureRoot}/home' 'appman' -f --byname",
      exitCode = 0,
      stdout = [=[
 YOU HAVE INSTALLED 2 PROGRAMS LOCALLY, AS "APPMAN"

 - APPNAME | DB | VERSION | TYPE | SIZE
 - ------- | -- | ------- | ---- | ----
 ◆ firefox | appman | 124.0 | appimage | 250.00 MiB
 ◆ floorp | 11.9 | appimage | 210.00 MiB
]=],
      stderr = "",
      success = true,
    },
  },
  expect = {
    success = true,
    commands = {
      "printf '%s\\n%s\\n' \"${HOME:-.}\" \"${XDG_CACHE_HOME:-${HOME:-.}/.cache}/reqpack\"",
      "test -f '${fixtureRoot}/home/.config/appman/appman-config' >/dev/null 2>&1",
      "command -v 'appman' >/dev/null 2>&1",
      "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C SHELL=/bin/sh XDG_CONFIG_HOME='${fixtureRoot}/home/.config' XDG_CACHE_HOME='${fixtureRoot}/home/.cache' XDG_DATA_HOME='${fixtureRoot}/home/.local/share' HOME='${fixtureRoot}/home' 'appman' -f --byname",
    },
    events = { "listed" },
    eventPayloads = {
      listed = "{1=<lua-value>, 2=<lua-value>}"
    },
    resultCount = 2,
    resultName = "firefox",
    resultVersion = "124.0",
  },
}
