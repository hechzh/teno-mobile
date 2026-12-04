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

test('reconnect resumes a file automatically and the legacy pause command is inert', () => {
  const {sim, advance} = rig();
  sim.control('scan'); advance(3000); sim.control('sync'); advance(1100);
  const first=sim.view().device.receivedBytes;
  sim.control('cancelTransfer'); advance(800);
  assert.ok(sim.view().device.receivedBytes>first);
  sim.debug('range'); const checkpoint=sim.view().device.receivedBytes;
  advance(65000); assert.equal(sim.view().device.syncStage,'waiting_device');
  assert.equal(sim.view().device.receivedBytes,checkpoint);
  sim.debug('range'); advance(20000);
  assert.equal(sim.view().drafts.length,1); assert.equal(sim.card.length,0);
});

for(const fault of ['stall','timeout','device_stop','wrong_file','early_end','missing_end','failure']){
  test('automatic, single completion after '+fault,()=>{
    const {sim,advance}=rig();
    sim.control('scan');advance(2000);sim.debug(fault);sim.control('sync');advance(1200);
    const checkpoint=sim.view().device.receivedBytes;
    assert.ok(checkpoint>0);assert.equal(sim.saved.length,0);
    if(fault==='stall'||fault==='timeout'){
      advance(30000);assert.equal(sim.stage,'waiting_data');assert.ok(sim.received>=checkpoint);
    }
    advance(150000);assert.equal(sim.saved.length,1);assert.equal(sim.card.length,0);
    sim.control('sync');advance(150000);assert.equal(sim.saved.length,1);
  });
}
test('tab reload restores only the same account checkpoint',()=>{
  const {sim,advance}=rig();const entries=new Map();
  const storage={getItem:key=>entries.get(key),setItem:(key,value)=>entries.set(key,value)};
  sim.bind('first',storage);sim.control('scan');advance(2000);sim.control('sync');advance(1400);
  const second=rig();second.sim.bind('second',storage);assert.equal(second.sim.received,0);
  const restored=rig();restored.sim.bind('first',storage);assert.equal(restored.sim.received,sim.received);
  restored.advance(20000);assert.equal(restored.sim.saved.length,1);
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
