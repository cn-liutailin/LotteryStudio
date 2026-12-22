// Windows / Node 22+. Creates synthetic tickets in an isolated profile. No device is opened.
const fs = require("node:fs");
const path = require("node:path");
const os = require("node:os");
const {spawnSync} = require("node:child_process");
const qr = require("../web/vendor/qrcode.js");
const {issue} = require("../web/credential.js");
const base = path.resolve(__dirname, "..");
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "lottery-camera-"));
function fixture(name, value, unit) {
  const code = qr(0, "M");
  code.addData(value, "Byte");
  code.make();
  fs.writeFileSync(path.join(tmp, name + ".gif"), Buffer.from(code.createDataURL(unit, 4*unit).split(",")[1], "base64"));
}
(async () => {
  const event = {id:"STUDIO-DEMO", min_year:1900, max_year:2099};
  const data = {name:"测试", id:"2025000001", type:"staff"};
  const issued = await issue(event, data);
  fixture("valid", issued.qr, 12);
  fixture("other", (await issue({...event, id:"OTHER"}, data)).qr, 6);
  fixture("link", "https://example.org/", 6);
  fixture("invalid", issued.qr.slice(0,-1), 6);
  fixture("unknown", (await issue(event, {...data,id:"2025000099"})).qr, 6);
  const args = ["--headless","--path", path.join(base,"godot"), "--quit-after","4000",
    "--log-file", path.join(tmp,"test.log"), "--script",path.join(base,"godot/tests/camera.gd")];
  const child = spawnSync(process.argv[2] || "godot", args, {
    env:{...process.env, APPDATA:tmp, LOTTERY_TEST:tmp}, encoding:"utf8", timeout:40000, windowsHide:true
  });
  process.stdout.write(child.stdout || "");
  process.stderr.write(child.stderr || "");
  if (child.error) throw child.error;
  if (child.status || !child.stdout.includes("CAMERA PASS") || /SCRIPT ERROR|^ERROR:/m.test(child.stderr))
    throw Error("Camera test failed");
})().catch(e => { console.error(e); process.exitCode=1; }).finally(() => {
  if (path.dirname(tmp) === path.resolve(os.tmpdir()) && path.basename(tmp).startsWith("lottery-camera-"))
    fs.rmSync(tmp, {recursive:true,force:true});
});
