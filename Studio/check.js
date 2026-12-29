// Exact per-game launcher contract. No installed game is needed.
const assert = require("node:assert/strict");
const game = process.env.UC_FIXTURE
  ? JSON.parse(Buffer.from(process.env.UC_FIXTURE,"base64"))
  : require("./game.json");

assert.equal(game.key, "sws");
assert.equal(game.bundle, "pt.retroshop.ultimatesws");
assert.equal(game.app, "Ultimate SWS.app");
assert.equal(game.support, "UltimateSWS/save");
assert.equal(new Set(game.profiles.map(p => p.label)).size, 3);
assert.deepEqual(game.profiles.map(p => p.args), [
  [
    "--renderer=accel",
    "--vsync=on",
    "--scaling=smooth",
    "--subpixel=on"
  ],
  [
    "--renderer=accel",
    "--vsync=on",
    "--scaling=sharp",
    "--subpixel=off"
  ],
  []
]);
console.log("PASS",process.platform,process.arch,game.key,"one bundle, three profiles");
