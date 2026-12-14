const { spawn, execFileSync } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

class MihomoManager {
  constructor() {
    this.configDir = path.join(os.homedir(), '.config', 'mizuproxy');
    this.configPath = path.join(this.configDir, 'config.yaml');
    this.process = null;
    this.logs = [];
  }

  get isRunning() {
    return this.process !== null && !this.process.killed;
  }

  findBinary() {
    const exe = process.platform === 'win32' ? 'mihomo.exe' : 'mihomo';
    const candidates = [
      path.join(this.configDir, exe),
      '/opt/homebrew/bin/mihomo',
      '/usr/local/bin/mihomo',
      '/usr/bin/mihomo'
    ];

    for (const p of candidates) {
      if (fs.existsSync(p)) return p;
    }

    try {
      const cmd = process.platform === 'win32' ? 'where' : 'which';
      const found = execFileSync(cmd, [exe], { encoding: 'utf8' }).trim().split(/\r?\n/)[0];
      if (found && fs.existsSync(found)) return found;
    } catch {
      // Not in PATH
    }
    return null;
  }

  ensureDefaultConfig() {
    if (!fs.existsSync(this.configDir)) {
      fs.mkdirSync(this.configDir, { recursive: true });
    }
    if (!fs.existsSync(this.configPath)) {
      const starter = [
        'mixed-port: 7890',
        'allow-lan: false',
        'mode: rule',
        'log-level: info',
        'external-controller: 127.0.0.1:9090',
        '',
        'proxies: []',
        '',
        'proxy-groups:',
        '  - name: PROXY',
        '    type: select',
        '    proxies:',
        '      - DIRECT',
        '',
        'rules:',
        '  - MATCH,PROXY',
        ''
      ].join('\n');
      fs.writeFileSync(this.configPath, starter, 'utf8');
    }
  }

  start() {
    if (this.isRunning) return;
    const binary = this.findBinary();
    if (!binary) {
      const hint = process.platform === 'win32'
        ? `未找到 mihomo.exe，請將 mihomo.exe 放到 ${this.configDir} 或加入 PATH`
        : '未找到 mihomo 核心，請先安裝 mihomo 並加入 PATH';
      throw new Error(hint);
    }

    this.ensureDefaultConfig();
    const proc = spawn(binary, ['-d', this.configDir], { stdio: ['ignore', 'pipe', 'pipe'] });
    this.process = proc;
    this.appendLog(`[MizuProxy] mihomo started (${binary})`);

    const onData = (chunk) => {
      const text = chunk.toString('utf8').trim();
      if (text) this.appendLog(text);
    };

    proc.stdout.on('data', onData);
    proc.stderr.on('data', onData);
    proc.on('exit', (code) => {
      this.appendLog(`[MizuProxy] mihomo exited (${code ?? 0})`);
      this.process = null;
    });
  }

  stop() {
    if (!this.process) return;
    this.process.kill();
    this.process = null;
    this.appendLog('[MizuProxy] mihomo stopped');
  }

  appendLog(text) {
    const lines = text.split(/\r?\n/).filter(Boolean);
    this.logs.push(...lines);
    if (this.logs.length > 120) {
      this.logs = this.logs.slice(-120);
    }
  }
}

module.exports = { MihomoManager };
