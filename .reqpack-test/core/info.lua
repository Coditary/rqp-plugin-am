return {
  name = "am info package",
  request = {
    action = "info",
    system = "am",
    prompt = "firefox",
  },
  fixtureRoot = "../fixtures-info",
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
      match = "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C SHELL=/bin/sh XDG_CONFIG_HOME='${fixtureRoot}/home/.config' XDG_CACHE_HOME='${fixtureRoot}/home/.cache' XDG_DATA_HOME='${fixtureRoot}/home/.local/share' HOME='${fixtureRoot}/home' 'appman' -a 'firefox'",
      exitCode = 0,
      stdout = [=[
 PACKAGE: firefox
  STATUS: installed

  Installed version: 124.0
  Disk usage: 250 MB

  Firefox web browser.
  Stable browser for daily use.

  Fast, standards-compliant rendering engine.

  DATABASE: appman

  SOURCE:
  https://www.mozilla.org/firefox/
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
      "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C SHELL=/bin/sh XDG_CONFIG_HOME='${fixtureRoot}/home/.config' XDG_CACHE_HOME='${fixtureRoot}/home/.cache' XDG_DATA_HOME='${fixtureRoot}/home/.local/share' HOME='${fixtureRoot}/home' 'appman' -a 'firefox'",
    },
    events = { "informed" },
    eventPayloads = {
      informed = "{binaries=<lua-value>, description=Firefox web browser. Stable browser for daily use.\n\nFast, standards-compliant rendering engine., homepage=https://www.mozilla.org/firefox/, installed=true, installedSize=250 MB, latestVersion=124.0, name=firefox, packageId=firefox, repository=appman, size=250 MB, sourceUrl=https://www.mozilla.org/firefox/, status=installed, summary=Firefox web browser. Stable browser for daily use., system=am, version=124.0}"
    },
    resultCount = 1,
    resultName = "firefox",
    resultVersion = "124.0",
  },
}
