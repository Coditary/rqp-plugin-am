return {
  name = "am install bootstraps appman",
  request = {
    action = "install",
    system = "am",
    packages = {
      { name = "firefox" }
    },
  },
  fixtureRoot = "../fixtures-install",
  fixtureDirs = {
    "config/appman",
    "home/Applications",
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
      exitCode = 1,
      stdout = "",
      stderr = "",
      success = false,
    },
    {
      match = "mkdir -p '${fixtureRoot}/home/.config/appman' && mkdir -p '${fixtureRoot}/home/Applications' && printf '%s\\n' '${fixtureRoot}/home/Applications' > '${fixtureRoot}/home/.config/appman/appman-config'",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "command -v 'appman' >/dev/null 2>&1",
      exitCode = 1,
      stdout = "",
      stderr = "",
      success = false,
    },
    {
      match = "test -x '${fixtureRoot}/cache/reqpack/plugins/am/appman' >/dev/null 2>&1",
      exitCode = 1,
      stdout = "",
      stderr = "",
      success = false,
    },
    {
      match = "command -v 'wget' >/dev/null 2>&1",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "mkdir -p '${fixtureRoot}/cache/reqpack/plugins/am' && wget -q 'https://raw.githubusercontent.com/ivan-hc/AM/main/APP-MANAGER' -O '${fixtureRoot}/cache/reqpack/plugins/am/appman' && chmod a+x '${fixtureRoot}/cache/reqpack/plugins/am/appman'",
      exitCode = 0,
      stdout = "",
      stderr = "",
      success = true,
    },
    {
      match = "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C SHELL=/bin/sh XDG_CONFIG_HOME='${fixtureRoot}/home/.config' XDG_CACHE_HOME='${fixtureRoot}/home/.cache' XDG_DATA_HOME='${fixtureRoot}/home/.local/share' HOME='${fixtureRoot}/home' '${fixtureRoot}/cache/reqpack/plugins/am/appman' -i 'firefox'",
      exitCode = 0,
      stdout = "Installed firefox\n",
      stderr = "",
      success = true,
    },
  },
  expect = {
    success = true,
    commands = {
      "printf '%s\\n%s\\n' \"${HOME:-.}\" \"${XDG_CACHE_HOME:-${HOME:-.}/.cache}/reqpack\"",
      "test -f '${fixtureRoot}/home/.config/appman/appman-config' >/dev/null 2>&1",
      "mkdir -p '${fixtureRoot}/home/.config/appman' && mkdir -p '${fixtureRoot}/home/Applications' && printf '%s\\n' '${fixtureRoot}/home/Applications' > '${fixtureRoot}/home/.config/appman/appman-config'",
      "command -v 'appman' >/dev/null 2>&1",
      "test -x '${fixtureRoot}/cache/reqpack/plugins/am/appman' >/dev/null 2>&1",
      "command -v 'wget' >/dev/null 2>&1",
      "mkdir -p '${fixtureRoot}/cache/reqpack/plugins/am' && wget -q 'https://raw.githubusercontent.com/ivan-hc/AM/main/APP-MANAGER' -O '${fixtureRoot}/cache/reqpack/plugins/am/appman' && chmod a+x '${fixtureRoot}/cache/reqpack/plugins/am/appman'",
      "NO_COLOR=1 LC_ALL=C LANG=C LANGUAGE=C SHELL=/bin/sh XDG_CONFIG_HOME='${fixtureRoot}/home/.config' XDG_CACHE_HOME='${fixtureRoot}/home/.cache' XDG_DATA_HOME='${fixtureRoot}/home/.local/share' HOME='${fixtureRoot}/home' '${fixtureRoot}/cache/reqpack/plugins/am/appman' -i 'firefox'",
    },
    events = { "installed", "success" },
    eventPayloads = {
      success = "ok",
    },
  },
}
