const test = require('node:test');
const assert = require('node:assert/strict');
const {JwdSimulator} = require('../web/jwd_simulator.js');
const {TenoWebRuntime} = require('../web/runtime.js');

function rig(autoConnect = true) {
  let time = 0, pending;
  const sim = new JwdSimulator(() => {}, {autoConnect, now: () => time,
    after(callback, delay) { pending = {at: time + delay, callback}; return 1; },
    cancel() { pending = null; }});
  function advance(ms) {
    const end = time + ms;
    while (pending && pending.at <= end) {
      const next = pending; pending = null; time = next.at; next.callback();
    }
    time = end;
  }
  return {sim, advance};
}

test('manual selection, connection consent, remembered reconnect and unpair', () => {
  const {sim, advance} = rig(false);
  sim.control('scan'); advance(1000);
  assert.equal(sim.view().device.connected, false);
  const [card] = sim.view().device.candidates;
  sim.control('connect', card.address); advance(1000);
  assert.equal(sim.view().device.authorized, true);
  sim.control('disconnect'); sim.control('discoverSilently'); advance(2000);
  assert.equal(sim.view().device.connected, false);
  sim.control('reconnectRemembered'); advance(1000);
  assert.equal(sim.view().device.name, card.name);
  sim.control('unpair');
  assert.equal(sim.view().device.rememberedIdentifier, '');
});

test('out-of-range scan, active capture, pause and resume use simulated time', () => {
  const {sim, advance} = rig();
  sim.debug('range'); sim.control('scan'); advance(3000);
  assert.equal(sim.view().device.candidates.length, 0);
  sim.debug('range'); sim.control('scan'); advance(3000);
  sim.control('start'); advance(2500); sim.control('pause'); advance(9000);
  assert.equal(sim.view().capture.elapsedMs, 2500);
  sim.control('resume'); advance(1500); sim.control('stop');
  assert.equal(sim.view().device.files.at(-1).duration_ms, 4000);
  assert.equal(sim.view().device.receiving, true);
  assert.deepEqual(sim.view().capture, {source: 'device', phase: 'saving', elapsedMs: 0});
  advance(20000);
  assert.deepEqual(sim.view().capture, {});
  assert.equal(sim.view().drafts.length, 2);
  assert.equal(sim.view().device.files.length, 0);
});

test('pause, link loss and verification failure preserve the file until a successful retry', () => {
  const {sim, advance} = rig();
  sim.control('scan'); advance(3000); sim.control('sync'); advance(1000);
  sim.control('cancelTransfer');
  const received = sim.view().device.receivedBytes;
  advance(3000); assert.equal(sim.view().device.receivedBytes, received);
  sim.control('sync'); sim.debug('drop'); advance(18000);
  assert.equal(sim.view().device.syncStage, 'failed');
  assert.equal(sim.view().drafts.length, 0);
  sim.control('connect'); advance(1000); sim.debug('failure'); sim.control('sync'); advance(10000);
  assert.equal(sim.view().device.status, 'Could not verify the saved recording.');
  assert.equal(sim.view().device.files.length, 1);
  sim.control('sync'); advance(10000); sim.control('sync');
  assert.equal(sim.view().drafts.length, 1);
  assert.equal(sim.view().drafts[0].simulated, true);
  assert.equal(sim.view().device.files.length, 0);
});

test('normal tabs lack a device, simulated operations do not call the network or import store', async () => {
  const options = {origin:'https://teno.invalid', storage:{getItem:()=>null, removeItem(){}},
    fetch() { throw new Error('unexpected network request'); }, store:{}};
  const ordinary = new TenoWebRuntime(options);
  assert.equal(ordinary.simulator, null);
  await assert.rejects(ordinary.call('jwd_control',{action:'scan'}));
  const app = new TenoWebRuntime({...options, jwdSimulation:true, simulatorClass:JwdSimulator});
  await assert.rejects(app.call('jwd_control',{action:'scan'}), /Account changed/);
  app.session = {id:'local-test'};
  assert.deepEqual(await app.call('request',{method:'POST',path:'/api/v1/recorders/prepare'}), {items:[]});
  await assert.rejects(app.call('request',{method:'POST',path:'/api/v1/recorders/claim'}));
  await assert.rejects(app.call('retryUpload',{id:'jwd-sim-001'}), /stay in this tab/);
  app.simulator.saved.push(app.simulator.card.shift());
  assert.equal(app.view().drafts.length,1);
  assert.equal(app.drafts.length,0);
  app.simulator.control('scan'); app.clear();
  assert.equal(app.simulator.timer,null);
  assert.equal(app.view().drafts.length,0);
});
