const { execFile } = require('child_process');
const { promisify } = require('util');

const execFileAsync = promisify(execFile);

class SystemProxyManager {
  async isEnabled() {
    try {
      if (process.platform === 'win32') {
        const { stdout } = await execFileAsync('reg', [
          'query',
          'HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings',
          '/v',
          'ProxyEnable'
        ]);
        return /0x1\b/i.test(stdout);
      }

      if (process.platform === 'linux') {
        const { stdout } = await execFileAsync('gsettings', ['get', 'org.gnome.system.proxy', 'mode']);
        return stdout.includes('manual');
      }

      if (process.platform === 'darwin') {
        const services = await this.macNetworkServices();
        if (!services.length) return false;
        const { stdout } = await execFileAsync('/usr/sbin/networksetup', ['-getwebproxy', services[0]]);
        return stdout.includes('Enabled: Yes');
      }
    } catch {
      return false;
    }
    return false;
  }

  async setProxy(enabled, host = '127.0.0.1', port = 7890) {
    if (process.platform === 'win32') {
      const regKey = 'HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Internet Settings';
      if (enabled) {
        await execFileAsync('reg', ['add', regKey, '/v', 'ProxyEnable', '/t', 'REG_DWORD', '/d', '1', '/f']);
        await execFileAsync('reg', ['add', regKey, '/v', 'ProxyServer', '/t', 'REG_SZ', '/d', `${host}:${port}`, '/f']);
      } else {
        await execFileAsync('reg', ['add', regKey, '/v', 'ProxyEnable', '/t', 'REG_DWORD', '/d', '0', '/f']);
      }
      return;
    }

    if (process.platform === 'linux') {
      if (enabled) {
        await execFileAsync('gsettings', ['set', 'org.gnome.system.proxy', 'mode', 'manual']);
        await execFileAsync('gsettings', ['set', 'org.gnome.system.proxy.http', 'host', host]);
        await execFileAsync('gsettings', ['set', 'org.gnome.system.proxy.http', 'port', String(port)]);
        await execFileAsync('gsettings', ['set', 'org.gnome.system.proxy.https', 'host', host]);
        await execFileAsync('gsettings', ['set', 'org.gnome.system.proxy.https', 'port', String(port)]);
        await execFileAsync('gsettings', ['set', 'org.gnome.system.proxy.socks', 'host', host]);
        await execFileAsync('gsettings', ['set', 'org.gnome.system.proxy.socks', 'port', String(port)]);
      } else {
        await execFileAsync('gsettings', ['set', 'org.gnome.system.proxy', 'mode', 'none']);
      }
      return;
    }

    if (process.platform === 'darwin') {
      const services = await this.macNetworkServices();
      for (const service of services) {
        if (enabled) {
          await execFileAsync('/usr/sbin/networksetup', ['-setwebproxy', service, host, String(port)]);
          await execFileAsync('/usr/sbin/networksetup', ['-setsecurewebproxy', service, host, String(port)]);
          await execFileAsync('/usr/sbin/networksetup', ['-setsocksfirewallproxy', service, host, String(port)]);
          await execFileAsync('/usr/sbin/networksetup', ['-setwebproxystate', service, 'on']);
          await execFileAsync('/usr/sbin/networksetup', ['-setsecurewebproxystate', service, 'on']);
          await execFileAsync('/usr/sbin/networksetup', ['-setsocksfirewallproxystate', service, 'on']);
        } else {
          await execFileAsync('/usr/sbin/networksetup', ['-setwebproxystate', service, 'off']);
          await execFileAsync('/usr/sbin/networksetup', ['-setsecurewebproxystate', service, 'off']);
          await execFileAsync('/usr/sbin/networksetup', ['-setsocksfirewallproxystate', service, 'off']);
        }
      }
    }
  }

  async macNetworkServices() {
    const { stdout } = await execFileAsync('/usr/sbin/networksetup', ['-listallnetworkservices']);
    const lines = stdout
      .split(/\r?\n/)
      .map((s) => s.trim())
      .filter((s) => s && !s.startsWith('An asterisk') && !s.startsWith('*'));
    const preferred = lines.filter((s) => /wi-fi|ethernet|usb|thunderbolt/i.test(s));
    return preferred.length ? preferred : lines;
  }
}

module.exports = { SystemProxyManager };
