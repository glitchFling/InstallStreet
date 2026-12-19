'use strict';
const path = require('node:path');
const fs = require('node:fs/promises');
const { spawn } = require('node:child_process');
const { Updates } = require('./updates');

async function startInstaller({ installer, hash }, pid) {
  const helper = path.join(path.dirname(installer), 'UpdateHelper.exe');
  await fs.copyFile(path.join(__dirname, '../backend/UpdateHelper.exe'), helper, fs.constants.COPYFILE_EXCL);
  await new Promise((resolve, reject) => {
    const child = spawn(helper, [installer, hash, String(pid), '--cli'], { detached: true, stdio: 'ignore' });
    child.once('error', reject);
    child.once('spawn', () => { child.unref(); resolve(); });
  });
}

async function updateCli({ channel, pid, root, version, nightly = 0, request, install = startInstaller, log = console.log }) {
  if (!Number.isSafeInteger(pid) || pid <= 0) throw new Error('Missing InstallStreet process ID.');
  const updates = new Updates({ version, root, request });
  updates.on('state', state => { if (state.phase !== 'error') log(state.message); });
  await updates.check(channel, nightly);
  if (!updates.release) return;
  await updates.download();
  await install(updates.downloaded, pid);
  log('Windows Installer will start after ist exits. A portable folder is left unchanged.');
  log('Update logs: ' + path.dirname(updates.downloaded.installer));
}

if (require.main === module) {
  const { version, nightly } = require('../package.json');
  updateCli({
    channel: process.argv[2], pid: Number(process.argv[3]), version, nightly,
    root: path.join(process.env.APPDATA, 'InstallStreet')
  }).catch(error => { console.error(error.message); process.exitCode = 1; });
}

module.exports = { updateCli };
