return {
  name = "am sandbox install fails without helper",
  request = {
    action = "install",
    system = "am",
    packages = {
      { name = "firefox", flags = { "sandbox" } }
    },
  },
  fixtureRoot = "../fixtures-install-sandbox-missing-helper",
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
      exitCode = 1,
      stdout = "",
      stderr = "",
      success = false,
    },
  },
  expect = {
    success = false,
    commands = {
      "command -v 'aisap' >/dev/null 2>&1",
      "command -v 'sas' >/dev/null 2>&1",
    },
    events = { "failed" },
    eventPayloads = {
      failed = "sandbox requires aisap or sas",
    },
  },
}
