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
      this.fault = null;
      this.current = null;
      this.nextId = 0;
      this.card = [this.file(14000)];
      this.saved = [];
      this.capture = null;
    }

    unbind() {
      this.persist(); this.storage=null; this.scope=null; this.reset();
    }

    bind(scope, storage) {
      if (!scope || !storage || this.scope === scope) return;
      this.scope = scope;
      this.storage = storage;
      this.reset();
      try {
        const saved = JSON.parse(storage.getItem('teno.jwd.checkpoints.' + scope) || 'null');
        if (saved && Array.isArray(saved.card) && Array.isArray(saved.saved)) {
          this.card = saved.card; this.saved = saved.saved; this.nextId = saved.nextId;
          this.remembered = saved.remembered; this.manualDisconnect = saved.manualDisconnect === true;
          this.current = this.card.find(f => f.id === saved.current) || null;
          this.received = this.current?.received || 0;
          if (this.current) { this.stage = 'waiting_device'; this.scan(true); }
        }
      } catch (_) { /* Storage can be unavailable in private browsing. */ }
    }

    persist() {
      if (!this.storage || !this.scope) return;
      try {
        this.storage.setItem('teno.jwd.checkpoints.' + this.scope, JSON.stringify({
          card:this.card, saved:this.saved, nextId:this.nextId, current:this.current?.id,
          remembered:this.remembered, manualDisconnect:this.manualDisconnect
        }));
      } catch (_) { /* The in-memory transfer still works. */ }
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
      this.timer = this.after(() => { this.timer = null; action(); this.persist(); this.notify(); }, delay);
    }

    elapsed() {
      return this.capture.elapsed + (this.capture.since == null ? 0 : Math.max(0, this.now() - this.capture.since));
    }

    view() {
      const transferring = this.connected && ['receiving', 'recovering','waiting_data','waiting_end','verifying'].includes(this.stage);
      const candidate = {address, name, jwd: true, name_match: true, has_key: true, rssi: -44, gatt_status: 'verified'};
      return {
        device: {connected: this.connected, authorized: this.connected, scanning: this.scanning,
          busy: this.connecting, receiving: transferring, receivedBytes: this.received,
          expectedBytes: this.current?.size || 0, name: this.connected ? name : '',
          identifier: this.connected ? address : '', rememberedName: this.remembered ? name : '',
          rememberedIdentifier: this.remembered ? address : '', battery: this.connected ? '78%' : '',
          firmwareVersion: this.connected ? '1.2.0 SIM' : '', syncStage: this.stage, status: this.status,
          candidates: this.found && this.available ? [candidate] : [], files: this.card.filter(f => this.connected || f === this.current).map(f => ({...f, sync_task: f === this.current || f.retryAt > 0, sync_active: f === this.current}))},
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
      const interrupted = !!this.current;
      this.connected = this.scanning = this.connecting = this.found = false;
      this.manualDisconnect = manual;
      this.stage = interrupted && !manual ? 'waiting_device' : '';
      this.status = interrupted && !manual ? 'Waiting for recorder' : 'Recorder not connected';
      if (!manual && interrupted && this.available) this.later(1800, () => this.scan(true));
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
        if (this.connected && this.current) this.sync();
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

    retry(file, fresh = false) {
      file.attempts = (file.received || 0) > (file.highWater || 0) ? 1 : (file.attempts || 0) + 1;
      file.highWater = Math.max(file.highWater || 0, file.received || 0);
      if (fresh) file.recheck = true;
      file.retryAt = this.now() + (file.attempts >= 3 ? 120000 : file.attempts === 2 ? 5000 : 1200);
      this.stage = 'recovering'; this.status = 'Resuming transfer';
      this.later(400, () => this.sync());
    }

    sync() {
      if (!this.connected || this.capture) return;
      if (!this.card.length) { this.stage=''; this.current=null; this.status='No new recordings'; return; }
      const file = this.card.find(f => (f.retryAt || 0) <= this.now());
      if (!file) {
        this.current = this.card.reduce((a,b) => a.retryAt <= b.retryAt ? a : b);
        this.received = this.current.received || 0;
        this.stage = 'waiting_retry'; this.status = 'Waiting to retry';
        this.later(Math.max(1, this.current.retryAt - this.now()), () => this.sync()); return;
      }
      this.current = file; this.received = file.received || 0;
      this.stage = this.received ? 'recovering' : 'receiving';
      this.status = 'Syncing from recorder';
      let wire = file.recheck ? 0 : Math.max(0, this.received - 4096);
      file.recheck = false;
      const step = () => {
        if (this.current !== file || !this.connected) return;
        if (this.fault && this.received > 0) {
          const fault=this.fault; this.fault=null;
          if (fault === 'stall' || fault === 'timeout') {
            this.later(30000, () => {
              this.stage='waiting_data';
              this.later(fault === 'stall' ? 15000 : 30000, fault === 'stall' ? step : () => this.retry(file));
            }); return;
          }
          if (fault === 'device_stop' || fault === 'wrong_file') { this.retry(file, fault==='wrong_file'); return; }
          file.tailFault = fault;
        }
        wire = Math.min(file.size, wire + Math.ceil(file.size / 18));
        file.received = this.received = Math.max(this.received, wire);
        this.stage = wire < this.received ? 'recovering' : 'receiving';
        if (wire < file.size) {
          if(file.tailFault==='early_end' && file.size-wire <= Math.ceil(file.size/18)){
            delete file.tailFault; this.later(1500,step);
          } else this.later(350,step);
          return;
        }
        if (file.tailFault) {
          const tail = file.tailFault; delete file.tailFault;
          this.stage='waiting_end';
          if (tail==='missing_end') { this.later(60000, () => this.retry(file)); return; }
          this.later(1500, verify); return;
        }
        verify();
      };
      const verify = () => {
        this.stage='verifying';
        this.later(650, () => {
          if (this.failNext) { this.failNext=false; this.retry(file,true); return; }
          if (!this.saved.some(f => f.id===file.id)) this.saved.unshift(file);
          this.card=this.card.filter(f => f.id!==file.id);
          this.current=null; this.received=0; this.stage=''; this.status='Recorder connected';
          if(this.card.length)this.sync();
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
            case 'sync':
              if (this.stage==='waiting_retry') for(const f of this.card) f.retryAt=0;
              if (!['receiving','verifying','waiting_data','waiting_end'].includes(this.stage)) this.sync();
              break;
            case 'cancelTransfer': break;
            default: throw new Error('Unsupported simulated device action');
          }
      }
      this.persist(); this.notify();
      return {};
    }

    debug(action) {
      switch (action) {
        case 'state': break;
        case 'range':
          this.available = !this.available;
          if (!this.available) this.disconnect(false);
          else if (this.current && !this.manualDisconnect) this.scan(true);
          break;
        case 'drop': this.disconnect(false); break;
        case 'failure': this.failNext = !this.failNext; break;
        case 'stall': case 'timeout': case 'device_stop': case 'wrong_file': case 'early_end': case 'missing_end':
          this.fault=action; break;
        case 'reset': this.reset(); break;
        default: throw new Error('Unknown simulator setting');
      }
      if (action !== 'state') { this.persist(); this.notify(); }
      return {available: this.available, failNext: this.failNext, connected: this.connected};
    }
  }
  if (typeof module !== 'undefined') module.exports = {JwdSimulator};
  if (typeof window !== 'undefined') window.TenoJwdSimulator = JwdSimulator;
})();
