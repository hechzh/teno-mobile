// An in-memory recorder transport for exercising the real device UI in a browser tab.
(() => {
  'use strict';
  const address = 'sim-jwd-01';
  const name = 'VTR7860_P_DEMO0001';

  class JwdSimulator {
    constructor(notify, {autoConnect = true, after = (fn, ms) => setTimeout(fn, ms), cancel = id => clearTimeout(id), now = Date.now} = {}) {
      this.notify = notify;
      this.autoConnect = autoConnect;
      this.after = after;
      this.cancel = cancel;
      this.now = now;
      this.reset();
    }

    reset() {
      this.stopTimer();
      this.available = true;
      this.failNext = false;
      this.remembered = false;
      this.connected = false;
      this.scanning = false;
      this.connecting = false;
      this.found = false;
      this.manualDisconnect = false;
      this.stage = '';
      this.status = '';
      this.received = 0;
      this.nextId = 0;
      this.card = [this.file(14000)];
      this.saved = [];
      this.capture = null;
    }

    file(duration) {
      const number = String(++this.nextId).padStart(3, '0');
      return {id: 'jwd-sim-' + number, name: 'JWD DEMO ' + number, duration_ms: duration,
        size: Math.max(32000, duration * 8), created_at: new Date(this.now()).toISOString()};
    }

    stopTimer() {
      if (this.timer != null) this.cancel(this.timer);
      this.timer = null;
    }

    later(delay, action) {
      this.stopTimer();
      this.timer = this.after(() => { this.timer = null; action(); this.notify(); }, delay);
    }

    elapsed() {
      return this.capture.elapsed + (this.capture.since == null ? 0 : Math.max(0, this.now() - this.capture.since));
    }

    view() {
      const transferring = this.stage === 'receiving' || this.stage === 'verifying';
      const candidate = {address, name, jwd: true, name_match: true, has_key: true, rssi: -44, gatt_status: 'verified'};
      return {
        device: {connected: this.connected, authorized: this.connected, scanning: this.scanning,
          busy: this.connecting, receiving: transferring, receivedBytes: this.received,
          expectedBytes: this.card[0]?.size || 0, name: this.connected ? name : '',
          identifier: this.connected ? address : '', rememberedName: this.remembered ? name : '',
          rememberedIdentifier: this.remembered ? address : '', battery: this.connected ? '78%' : '',
          firmwareVersion: this.connected ? '1.2.0 SIM' : '', syncStage: this.stage, status: this.status,
          candidates: this.found && this.available ? [candidate] : [], files: this.connected ? this.card : []},
        capture: this.capture ? {source: 'device', phase: this.capture.since == null ? 'paused' : 'recording',
          elapsedMs: this.elapsed(), localId: this.capture.file.id, notes: this.capture.notes}
          : transferring ? {source: 'device', phase: 'saving', elapsedMs: 0} : {},
        drafts: this.saved.map(f => ({...f, title: f.name, kind: 'recording', source: 'jwd_ble',
          simulated: true, status: 'saved', recording_id: '', file_id: '',
          processing: {stage: 'saved', preserved: {local_file: true}}})),
      };
    }

    disconnect(manual) {
      this.stopTimer();
      if (this.capture) this.finishRecording();
      const interrupted = ['receiving', 'verifying'].includes(this.stage);
      this.connected = this.scanning = this.connecting = this.found = false;
      this.manualDisconnect = manual;
      this.stage = interrupted ? 'failed' : '';
      this.status = interrupted ? 'Recorder sync interrupted' : 'Recorder not connected';
    }

    scan(silent) {
      if (this.connected || this.connecting || this.scanning || (silent && (!this.remembered || this.manualDisconnect))) return;
      this.scanning = true;
      this.found = false;
      this.status = 'Scanning for recorders';
      this.later(850, () => {
        this.scanning = false;
        this.found = this.available;
        this.status = this.available ? 'Recorder found' : 'No recorders found';
        if (this.found && (this.autoConnect || silent)) this.connect();
      });
    }

    connect() {
      if (this.connecting || this.connected) return;
      this.scanning = false;
      this.connecting = true;
      this.status = 'Connecting to recorder';
      this.later(850, () => {
        this.connecting = false;
        this.connected = this.available;
        if (this.connected) {
          this.remembered = true;
          this.manualDisconnect = false;
        }
        this.status = this.connected ? 'Recorder connected' : 'No recorders found';
      });
    }

    tickRecording() {
      this.later(500, () => { if (this.capture && this.capture.since != null) this.tickRecording(); });
    }

    finishRecording() {
      const file = this.capture.file;
      file.duration_ms = this.elapsed();
      file.size = Math.max(32000, file.duration_ms * 8);
      this.card.push(file);
      this.capture = null;
      this.stopTimer();
    }

    sync() {
      if (this.capture || ['receiving', 'verifying'].includes(this.stage)) return;
      if (!this.card.length) { this.status = 'No new recordings'; return; }
      this.stage = 'receiving';
      this.status = 'Syncing from recorder';
      const step = () => {
        const file = this.card[0];
        this.received = Math.min(file.size, this.received + Math.ceil(file.size / 18));
        if (this.received < file.size) { this.later(350, step); return; }
        this.stage = 'verifying';
        this.later(650, () => {
          this.received = 0;
          if (this.failNext) {
            this.failNext = false;
            this.stage = 'failed';
            this.status = 'Could not verify the saved recording.';
            return;
          }
          this.saved.unshift(this.card.shift());
          this.stage = '';
          this.status = 'Recorder connected';
          if (this.card.length) this.sync();
        });
      };
      this.later(350, step);
    }

    control(action, id) {
      if (id && id !== address) throw new Error('Unknown simulated recorder');
      switch (action) {
        case 'scan': case 'compatibilityScan': this.scan(false); break;
        case 'discoverSilently': this.scan(true); break;
        case 'probe': case 'connect': case 'reconnectRemembered': this.connect(); break;
        case 'disconnect': this.disconnect(true); break;
        case 'unpair': this.disconnect(true); this.remembered = false; break;
        default:
          if (!this.connected) throw new Error('Recorder not connected');
          switch (action) {
            case 'refresh': break;
            case 'start':
              if (this.capture || ['receiving','verifying'].includes(this.stage)) throw new Error('Recorder is busy');
              this.capture = {file: this.file(0), notes: '', elapsed: 0, since: this.now(), options: {}};
              this.tickRecording(); break;
            case 'pause':
              if (this.capture && this.capture.since != null) {
                this.capture.elapsed = this.elapsed(); this.capture.since = null; this.stopTimer();
              }
              break;
            case 'resume':
              if (this.capture && this.capture.since == null) { this.capture.since = this.now(); this.tickRecording(); }
              break;
            case 'stop':
              if (this.capture) { this.finishRecording(); this.sync(); }
              break;
            case 'sync': this.sync(); break;
            case 'cancelTransfer':
              if (['receiving','verifying'].includes(this.stage)) {
                this.stopTimer(); this.stage = 'paused'; this.status = 'Transfer paused';
              }
              break;
            default: throw new Error('Unsupported simulated device action');
          }
      }
      this.notify();
      return {};
    }

    debug(action) {
      switch (action) {
        case 'state': break;
        case 'range':
          this.available = !this.available;
          if (!this.available) this.disconnect(false);
          break;
        case 'drop': this.disconnect(false); break;
        case 'failure': this.failNext = !this.failNext; break;
        case 'reset': this.reset(); break;
        default: throw new Error('Unknown simulator setting');
      }
      if (action !== 'state') this.notify();
      return {available: this.available, failNext: this.failNext, connected: this.connected};
    }
  }
  if (typeof module !== 'undefined') module.exports = {JwdSimulator};
  if (typeof window !== 'undefined') window.TenoJwdSimulator = JwdSimulator;
})();
