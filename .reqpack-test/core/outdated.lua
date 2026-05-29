return {
  name = "am outdated empty",
  request = {
    action = "outdated",
    system = "am",
  },
  expect = {
    success = true,
    commands = {},
    events = { "outdated" },
    resultCount = 0,
  },
}
