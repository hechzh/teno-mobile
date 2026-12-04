#!/usr/bin/env python3
"""Send only reviewed build summaries/assets to the private Teno development API.

Credentials are read from an environment variable or a protected file, never an
argument. The durable outbox contains no credentials. Re-run with --retry to
resume the exact same report, including its original source timestamp.
"""
import argparse
import hashlib
import http.client
import json
import os
import re
import ssl
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urlsplit, urlencode

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_URL = 'https://54-214-180-183.sslip.io'


def words(zh, en): return {'zh': zh, 'en': en}
def sha(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as f:
        for block in iter(lambda: f.read(1024 * 1024), b''): h.update(block)
    return h.hexdigest()


def configuration(credential=None):
    config = json.loads(Path(credential).read_text(encoding='utf-8')) if credential else {}
    token = os.environ.get('TENO_DEVELOPMENT_TOKEN') or config.get('token')
    base = os.environ.get('TENO_DEVELOPMENT_URL') or config.get('base_url', DEFAULT_URL)
    url = urlsplit(base)
    if url.scheme != 'https' or url.hostname != '54-214-180-183.sslip.io' or url.port not in (None, 443) or url.username or url.password or url.query:
        raise ValueError('Reporting destination must be the configured Teno HTTPS host')
    if not token or not token.startswith('tenodev_'): raise ValueError('Dedicated reporting credential unavailable')
    return base.rstrip('/'), token


def request(config, method, path, body=None, file=None):
    base, token = config
    parsed = urlsplit(base)
    for attempt in range(3):
        connection = http.client.HTTPSConnection(parsed.hostname, timeout=180, context=ssl.create_default_context())
        try:
            data = json.dumps(body, ensure_ascii=False).encode() if body is not None else b''
            length = Path(file).stat().st_size if file else len(data)
            connection.putrequest(method, path)
            connection.putheader('Authorization', 'Bearer ' + token)
            connection.putheader('Content-Type', 'application/octet-stream' if file else 'application/json')
            connection.putheader('Content-Length', str(length)); connection.endheaders()
            if file:
                with Path(file).open('rb') as f:
                    for block in iter(lambda: f.read(1024 * 1024), b''): connection.send(block)
            elif data: connection.send(data)
            response = connection.getresponse(); result = response.read(1024 * 1024)
            if response.status >= 400:
                if response.status in (429, 502, 503, 504) and attempt < 2:
                    time.sleep(2 ** attempt); continue
                # Do not echo response bodies; they may contain uploaded data.
                raise ValueError('Development API returned HTTP ' + str(response.status))
            return json.loads(result)
        except (OSError, http.client.HTTPException):
            if attempt == 2: raise RuntimeError('Development API connection failed') from None
            time.sleep(2 ** attempt)
        finally: connection.close()


def send(envelope, config, outbox):
    outbox = Path(outbox); outbox.mkdir(parents=True, exist_ok=True)
    encoded = json.dumps(envelope, ensure_ascii=False, sort_keys=True)
    receipt = outbox / (hashlib.sha256(encoded.encode()).hexdigest()[:24] + '.json')
    if receipt.exists():
        previous = json.loads(receipt.read_text(encoding='utf-8'))
        if previous.get('status') == 'published': return previous['result']
    state = {'status': 'pending', 'envelope': envelope}
    receipt.write_text(json.dumps(state, ensure_ascii=False, indent=2), encoding='utf-8')
    try:
        report = dict(envelope['report']); report['assets'] = list(report.get('assets', []))
        for asset in envelope.get('files', []):
            path = Path(asset['path']); actual = sha(path)
            if actual != asset['sha256']: raise ValueError('Local artifact hash changed')
            if path.stat().st_size > 250 * 1024 * 1024: raise ValueError('Artifact exceeds 250 MiB')
            uploaded = request(config, 'PUT', '/api/v1/development-reporting/assets/' + actual + '?' + urlencode({'kind': asset['kind'], 'filename': asset.get('filename', path.name)}), file=path)
            report['assets'].append({'id': uploaded['id'], 'label': asset['label']})
        result = request(config, 'POST', '/api/v1/development-reporting/results', report)
        state.update(status='published', result=result, completed_at=datetime.now(timezone.utc).isoformat())
        receipt.write_text(json.dumps(state, ensure_ascii=False, indent=2), encoding='utf-8')
        return result
    except Exception:
        state['status'] = 'retryable'; state['last_attempt_at'] = datetime.now(timezone.utc).isoformat()
        receipt.write_text(json.dumps(state, ensure_ascii=False, indent=2), encoding='utf-8')
        try: request(config, 'POST', '/api/v1/development-reporting/failure', {})
        except Exception: pass
        raise


def ci_envelope(platform, status, outbox):
    run = os.environ['GITHUB_RUN_ID']; attempt = os.environ.get('GITHUB_RUN_ATTEMPT', '1')
    number = f'gh-{run}-{attempt}-{platform}'
    cached = Path(outbox) / (number + '-prepared.json')
    if cached.exists(): return json.loads(cached.read_text(encoding='utf-8'))
    commit = os.environ['GITHUB_SHA']
    identity = None
    if platform == 'ios':
        from ios_metadata import metadata
        identity = metadata()
        # The existing history API uses three numeric version components. Keep
        # Apple's exact marketing version in the title/evidence, not the binary.
        version = identity['version'] + ('.0' if identity['version'].count('.') == 1 else '')
    else:
        version = re.search(r"versionName\s+['\"]([^'\"]+)", (ROOT / 'app/build.gradle').read_text())[1]
    ref = f'https://github.com/hechzh/teno-mobile/actions/runs/{run}'
    states = json.loads(os.environ.get('TENO_DEVELOPMENT_STEPS', '{}'))
    definitions = {'shared': ('Flutter 分析与自动测试', 'Flutter analysis and tests', 'unit'),
                   'android': ('Android 构建与 Lint', 'Android build and lint', 'static'),
                   'simulator': ('iOS 模拟器 XCTest', 'iOS simulator XCTest', 'simulator'),
                   'workspace-notes': ('工作空间与笔记 Flutter 回归', 'Flutter workspace and note regressions', 'unit'),
                   'device': ('iOS 未签名设备编译', 'iOS unsigned device compilation', 'static')}
    tests = []
    for key, value in states.items():
        if key in definitions:
            zh, en, environment = definitions[key]
            tests.append({'name': words(zh, en), 'status': {'success': 'passed', 'failure': 'failed', 'cancelled': 'skipped', 'skipped': 'skipped'}.get(value, 'pending'), 'environment': environment, 'source': ref})
    report = {'platform': platform, 'version': version, 'commit': commit, 'build_number': number,
              'occurred_at': datetime.now(timezone.utc).isoformat(), 'outcome': {'success': 'passed', 'failure': 'failed', 'cancelled': 'cancelled'}.get(status, 'unknown'),
              'implementation': 'unknown', 'physical': 'pending', 'distribution': 'evidence',
              'title': words('GitHub CI 构建结果（不替换内测基线）', 'GitHub CI result (does not replace the baseline)'),
              'tests': tests, 'sources': [{'label': 'GitHub Actions', 'reference': ref}],
              'pending': [words('真实设备与 JWD 联调须单独验收。', 'Physical device and JWD validation requires separate acceptance.')], 'assets': []}
    files = []
    if identity:
        report['title'] = words(f"iOS {identity['version']} / Build {identity['build']}：CI 验证", f"iOS {identity['version']} / Build {identity['build']}: CI verification")
        report['changes'] = [words(f"Bundle ID：{identity['bundle_id']}；App 内版本：{identity['version']}；Build：{identity['build']}。", f"Bundle ID: {identity['bundle_id']}; Apple marketing version: {identity['version']}; build: {identity['build']}.")]
    if identity and status == 'success':
        report['implementation'] = 'implemented'
        report['installation'] = words('解压 Xcode 工程，按 INSTALL.txt 用原 Apple Team 签名并覆盖安装。',
            'Extract the Xcode project and follow INSTALL.txt to sign with the original Apple Team and update the app.')
        for path, kind, label in [
            (ROOT / 'ios/build/handoff' / (identity['source_name'] + '.zip'), 'source', words('可签名 Xcode 工程', 'Xcode signing project')),
            (ROOT / 'ios/INSTALL.txt', 'evidence', words('iPhone 安装说明', 'iPhone installation guide')),
            (ROOT / 'ios/build/screenshots/01-login.png', 'screenshot', words('iOS 模拟器登录页', 'iOS simulator login screen')),
        ]:
            files.append({'path': str(path), 'sha256': sha(path), 'kind': kind, 'label': label})
        if states.get('workspace-notes') == 'success':
            report['changes'].extend([
                words('蓝牙录音按文件保存进度，停顿、掉线或尾包迟到时自动恢复。', 'Each recorder transfer keeps a file checkpoint and recovers after stalls, disconnects or late packets.'),
                words('已配对的录音卡在 App 打开或回到前台时尝试回连。首次添加时提供连接引导。',
                      'A paired recorder reconnects when the app opens or resumes. A guided flow helps add the first recorder.'),
                words('首页显示录音卡传输、校验和待上传状态。设备页提供固件版本、传输入口、断开和本机解绑。',
                      'Home shows recorder transfer, verification and upload status. Recorder details include firmware version, transfer, disconnect and local unpair.'),
                words('在首页新建或切换个人工作空间。录音与导入使用发起时的目标空间。',
                      'Create or switch personal workspaces on Home. Recordings and imports keep their starting workspace.'),
                words('首篇直达模板选择。其他笔记可换模板或删除后撤销，笔记显示时间和可编辑地点。',
                      'The first note opens the template picker. Other notes can change templates or be restored after deletion. Notes show time and an editable location.'),
                words('在「设置 → 外观与语言」选择语言。导入采用发起时的界面语言。',
                      'Choose the language in Settings under Appearance and language. Imports use the current interface language.'),
                words('录音同步到本机后可使用移动网络上传。离线时首页显示已保存录音，联网后继续上传。',
                      'Recorder files can upload over cellular. Home shows saved recordings while offline and the queue resumes when online.'),
            ])
            manifest = ROOT / 'ios/build/handoff' / identity['source_name'] / 'manifest.json'
            files.append({'path': str(manifest), 'sha256': sha(manifest), 'kind': 'evidence',
                          'filename': identity['source_name'] + '-manifest.txt',
                          'label': words('构建清单', 'Build manifest')})
            for name, label in [
                ('workspace-home-zh.png', words('工作空间首页', 'Workspace home')),
                ('workspace-library-zh.png', words('工作空间内的资料库', 'Library inside a workspace')),
                ('recorder-recovery-home-zh.png', words('首页自动恢复进度', 'Automatic recovery on Home')),
                ('recorder-offline-home-zh.png', words('录音卡离线同步状态', 'Offline recorder sync on Home')),
                ('cloud-processing-zh.png', words('云端处理设置', 'Cloud processing settings')),
                ('note-tabs-zh.png', words('录音笔记页', 'Recording notes')),
                ('primary-template-picker-zh.png', words('首篇笔记模板选择', 'Primary note template picker')),
            ]:
                path = ROOT / 'ios/build/screenshots/flutter' / name
                files.append({'path': str(path), 'sha256': sha(path), 'kind': 'screenshot', 'label': label})
            for name, label in [
                ('settings-zh-390-1.0.png', words('外观与语言', 'Appearance and language')),
                ('import-zh-android.png', words('导入面板', 'Import panel')),
            ]:
                path = ROOT / 'ios/build/screenshots/language' / name
                files.append({'path': str(path), 'sha256': sha(path), 'kind': 'screenshot', 'label': label})
            for name, label in [
                ('90-jwd-matches.png', words('添加录音卡', 'Add a recorder')),
                ('101-jwd-current-recorder.png', words('录音卡设备页', 'Recorder details')),
                ('102-jwd-home-sync.png', words('首页录音卡同步', 'Recorder sync on Home')),
            ]:
                path = ROOT / 'ios/build/screenshots/recorder/dark' / name
                files.append({'path': str(path), 'sha256': sha(path), 'kind': 'screenshot', 'label': label})
    # The server checks the IPA marketing version against its three-component
    # report version. Keep incompatible unsigned IPAs in the workflow artifact.
    ipa = ROOT / 'ios/build' / identity['ipa_name'] if identity else ROOT / f'ios/build/Teno-{version}-unsigned.ipa'
    if platform == 'ios' and identity['bundle_id'] == 'com.teno.app' and identity['version'] == version and status == 'success' and ipa.exists():
        report['distribution'] = 'unsigned'
        report['installation'] = words('未签名 IPA，需使用自己的 Apple 账号通过 AltStore 等工具重签；不能直接点开安装。实际 iPhone 安装尚待验收。保持原账号与安装标识，覆盖更新，不要先卸载。', 'Unsigned IPA: sign locally with your own Apple account using AltStore or equivalent. It cannot be installed directly. Physical iPhone installation is still pending. Preserve the same account and app identity; update without uninstalling.')
        files.append({'path': str(ipa), 'sha256': sha(ipa), 'kind': 'ipa', 'label': words('iOS 未签名设备构建', 'Unsigned iOS device build')})
    result = {'report': report, 'files': files}; cached.parent.mkdir(parents=True, exist_ok=True)
    cached.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding='utf-8')
    return result


def main():
    p = argparse.ArgumentParser()
    p.add_argument('--credential', type=Path)
    p.add_argument('--report', type=Path)
    p.add_argument('--retry', action='store_true')
    p.add_argument('--ci', choices=['android', 'ios']); p.add_argument('--status', default='unknown')
    p.add_argument('--outbox', type=Path, default=Path.home()/'.teno/development-outbox')
    args = p.parse_args(); config = configuration(args.credential)
    if args.retry:
        pending = [json.loads(f.read_text(encoding='utf-8')) for f in args.outbox.glob('*.json') if not f.name.endswith('-prepared.json')]
        for item in pending:
            if item.get('status') != 'published': send(item['envelope'], config, args.outbox)
        print('Pending development reports retried.'); return
    envelope = ci_envelope(args.ci, args.status, args.outbox) if args.ci else json.loads(args.report.read_text(encoding='utf-8'))
    result = send(envelope, config, args.outbox)
    print('Development result published:', result['id'], '(duplicate)' if result.get('duplicate') else '')


if __name__ == '__main__':
    try: main()
    except Exception as e:
        print('Development reporting failed; the previous server snapshot is preserved. Retry the saved outbox.', file=sys.stderr)
        if isinstance(e, (ValueError, RuntimeError)): print(str(e), file=sys.stderr)
        sys.exit(1)
