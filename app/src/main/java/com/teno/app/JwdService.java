package com.teno.app;

import android.annotation.SuppressLint;
import android.app.*;
import android.bluetooth.*;
import android.bluetooth.le.*;
import android.content.*;
import android.os.*;
import org.json.*;
import java.io.*;
import java.nio.charset.StandardCharsets;
import java.text.SimpleDateFormat;
import java.util.*;
import java.util.concurrent.*;

/** Hardware transport stays alive when the Activity is backgrounded. */
@SuppressLint("MissingPermission")
public final class JwdService extends Service implements JwdBle.Listener {
    public static volatile boolean active=false;
    static volatile boolean accountClosing;
    static final java.util.concurrent.atomic.AtomicLong sessionEpoch=new java.util.concurrent.atomic.AtomicLong();
    private static volatile long autoReconnectPausedEpoch=-1;
    static boolean autoReconnectPaused(){return autoReconnectPausedEpoch==sessionEpoch.get();}
    static void pauseAutoReconnect(){autoReconnectPausedEpoch=sessionEpoch.get();}
    private long connectionEpoch;
    private String connectionOwner="";
    private void captureConnectionSession(){
        String scope=store.scope();
        if(!scope.equals(connectionOwner)||connectionEpoch!=sessionEpoch.get()){
            found.clear();logs.clear();lastDraft="";
        }
        connectionEpoch=sessionEpoch.get();connectionOwner=scope;
    }
    private boolean signedIn(){return !accountClosing&&!store.scope().isEmpty()&&!store.token("access_token").isEmpty();}
    private boolean sessionCurrent(){return signedIn()&&connectionEpoch==sessionEpoch.get()&&connectionOwner.equals(store.scope());}
    public static volatile String snapshot="{}";
    private HandlerThread thread;private Handler handler;private JwdTransport ble;private Store store;
    private final ExecutorService decoder=Executors.newSingleThreadExecutor();
    private BluetoothLeScanner scanner;private BluetoothAdapter adapter;private PowerManager.WakeLock wake;
    private boolean scanning,compatibilityScanning,connected,authorized,converting,destroyed;
    private boolean autoDiscovery,autoProbing,manualVerifiedSelection;
    private boolean silentDiscovery,scanAfterDirectFailure;
    private volatile boolean foreground;
    private String verifiedCandidate="";
    private int serviceStartId;
    private ScanCallback currentScan;
    private final ArrayDeque<String> autoQueue=new ArrayDeque<>();
    private final HashSet<String> autoTried=new HashSet<>();
    private String preferredRecorder="";
    private String compatibilityToken="", originalForConnection="";
    private String selectedForPairing="",selectionOwner="";
    private long selectionEpoch=-1;
    private boolean hardwareReadOnLink;
    static final String REGISTRATION_UNAVAILABLE="This recorder did not return a hardware ID. Recording and syncing are still available.";
    static final String IDENTITY_TIMEOUT="The recorder connected, but did not return its hardware ID. Check the physical recorder before authorizing it.";
    private boolean pairingRequested,gattVerified;private int pairingVariant=-1;
    private String connectionStage="",pairingStage="";
    private String address="",deviceName="",message="Not connected",firmware="",capacity="",battery="Not received",directory="",pending="",recordName="",lastDraft="";
    private int recordState=-1;private long recordStart,recordPausedAt,recordPausedTotal,operation,lastData,lastPublish;
    private String startFolder = "", syncFolder = "", downloadFolder = "";
    private final LinkedHashMap<String,JSONObject> found=new LinkedHashMap<>();
    private final ArrayList<String> dirs=new ArrayList<>(),logs=new ArrayList<>();
    private final ArrayList<JSONObject> files=new ArrayList<>();
    private JwdProtocol.Receiver receiver;private File raw;
    private String downloadName="",downloadDir="",downloadScope="";private long downloadSeconds;private boolean endSeen;
    private boolean syncing,syncScheduled,deferSync;private String syncScope="",syncTarget="",syncError="";private int syncDirectory,syncRetry;
    private RecorderOwnership ownership;
    private long linkGeneration, requestedOffset, deferredUntil;
    private String recoveryStage="";
    private RecorderSyncTask checkpoint;
    private final LinkedHashMap<File,RecorderSyncTask> transferTasks=new LinkedHashMap<>();
    private final Runnable recoveryWake=()->{
        if(destroyed||!sessionCurrent()||autoReconnectPaused()||ownership.changing()||converting||receiver!=null||!pending.isEmpty())return;
        try{
            if(connected&&authorized&&recordState==0)startSync();
            else if(!connected)handle(new Intent("reconnect_remembered").putExtra("session_epoch",sessionEpoch.get()));
        }catch(Exception e){log(e.getMessage());}
    };
    private void wakeRecovery(long delay){handler.removeCallbacks(recoveryWake);handler.postDelayed(recoveryWake,Math.max(1000,delay));}
    private RecorderSyncTask task(String dir,String name,long seconds,String folder)throws IOException{
        RecorderSyncTask item=RecorderSyncTask.open(store.folder(),address,dir,name,seconds,folder);
        transferTasks.put(item.meta,item);return item;
    }
    private boolean cleanupFailed,cleanupBlocked;
    private static final String CLEANUP_FAILED="Could not remove some recorder files";
    private final ArrayList<JSONObject> syncFiles=new ArrayList<>();
    private boolean ownershipInventory,ownershipReading,ownershipReconnect;
    private int inventoryDirectory;
    private final ArrayList<String> inventoryEntries=new ArrayList<>();
    private final ArrayDeque<JSONObject> inventoryFiles=new ArrayDeque<>();
    @Override public IBinder onBind(Intent intent){return null;}
    @Override public void onCreate(){
        super.onCreate();store=new Store(this);thread=new HandlerThread("Teno-JWD");thread.start();handler=new Handler(thread.getLooper());ble=new JwdBle(this,handler,this);
        ownership=new RecorderOwnership(store,handler,new RecorderOwnership.Port(){
            public void sendKey(String key){try{
                if(!sessionCurrent()||!connected||!gattVerified)throw new IOException("Confirm the connected recorder first.");
                begin("auth","Connected. Checking device key…",15000);ble.send("APP&SK&"+key);
                if(ownership.authorizingDaily()){
                    long attempt=operation;
                    handler.postDelayed(()->{
                        if(!destroyed&&sessionCurrent()&&connected&&!authorized&&operation==attempt&&pending.equals("auth"))
                            try{ble.send("APP&SK&"+key);}catch(Exception e){ownership.fail(e.getMessage());}
                    },7000);
                }
            }catch(Exception e){ownership.fail(e.getMessage());}}
            public void verifyIdentity(){readIdentity("verified_identity");}
            public void reconnect(){reconnectOwnership();}
            public void inventory(){try{authorized=true;deferSync=true;ownershipInventory=true;inventoryDirectory=0;inventoryEntries.clear();inventoryFiles.clear();refresh();}catch(Exception e){problem(e.getMessage());}}
            public void unbind(){try{ownershipReconnect=true;begin("rotate","Updating recorder authorization",20000);ble.send("APP&BLE&OFF");}catch(Exception e){ownershipReconnect=false;problem(e.getMessage());}}
            public void ready(){try{authorized=true;silentDiscovery=false;connectionStage="gatt_ready";deferSync=false;autoDiscovery=false;syncTarget=store.pendingDeviceRecord(address);ble.send("APP&T&"+new SimpleDateFormat("yyyyMMddHHmmss",Locale.ROOT).format(new Date()));refresh();}catch(Exception e){problem(e.getMessage());}}
            public void changed(){message=ownership.message;publish();}
            public void close(String text){originalForConnection="";clearCompatibilityOffer();ownershipReconnect=false;ble.close();connected=false;authorized=false;pending="";operation++;message=text;publish();finishSilentDiscovery();}
            public void seek(){ble.close();connected=false;authorized=false;pending="";operation++;if(autoDiscovery){nextAutomaticProbe();}else try{scan(false);}catch(Exception e){problem(e.getMessage());}}
        });
        adapter=((BluetoothManager)getSystemService(BLUETOOTH_SERVICE)).getAdapter();
        IntentFilter pairingFilter=new IntentFilter(BluetoothDevice.ACTION_PAIRING_REQUEST);
        pairingFilter.addAction(BluetoothDevice.ACTION_FOUND);pairingFilter.addAction(BluetoothAdapter.ACTION_DISCOVERY_FINISHED);
        if(Build.VERSION.SDK_INT>=33)registerReceiver(pairingReceiver,pairingFilter,Context.RECEIVER_EXPORTED);else registerReceiver(pairingReceiver,pairingFilter);
        RecorderService.channel(this,"jwd","Recorder connection");
        wake=((PowerManager)getSystemService(POWER_SERVICE)).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK,"Teno:JwdTransfer");
    }
    private final BroadcastReceiver pairingReceiver=new BroadcastReceiver(){@Override public void onReceive(Context c,Intent i){
        if(BluetoothAdapter.ACTION_DISCOVERY_FINISHED.equals(i.getAction())){handler.post(()->{if(scanning&&compatibilityScanning)scanStop.run();});return;}
        BluetoothDevice device=i.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE);if(device==null)return;
        if(BluetoothDevice.ACTION_FOUND.equals(i.getAction())){
            String name=i.getStringExtra(BluetoothDevice.EXTRA_NAME);int rssi=i.getShortExtra(BluetoothDevice.EXTRA_RSSI,(short)-200);
            handler.post(()->{if(scanning&&compatibilityScanning)recordFound(device,name,rssi,false,"sdk_discovery");});return;
        }
        String mac=device.getAddress();int variant=i.getIntExtra(BluetoothDevice.EXTRA_PAIRING_VARIANT,-1);
        handler.post(()->{
            if(destroyed||!mac.equals(address)||(!connected&&!pending.equals("connect")&&!pending.equals("probe")&&!pending.equals("auth")))return;
            pairingRequested=true;pairingVariant=variant;pairingStage=connectionStage;
            message="Android requested Bluetooth pairing. Cancel the prompt and export diagnostics. This is separate from the device key.";
            log("System pairing request, type "+variant+", stage "+connectionStage+", service verified="+gattVerified);publish();
            // Do not read EXTRA_PAIRING_KEY, guess a PIN, call setPin, or confirm pairing for the user.
        });
    }};
    @Override public int onStartCommand(Intent intent,int flags,int startId){
        active=true;startForeground(13,notification("Recorder service"));foreground=true;
        if(intent==null){stopSelf();return START_NOT_STICKY;}
        handler.post(()->{
            serviceStartId=startId;
            try{handle(intent);}catch(Exception e){problem(e.getMessage());finishSilentDiscovery();}
            if("discover_silently".equals(intent.getAction())&&!silentDiscovery&&!connected&&!scanning&&!converting&&!syncing&&pending.isEmpty())releaseIdleDiscovery();
        });return START_NOT_STICKY;
    }
    private Notification notification(String text){
        PendingIntent open=PendingIntent.getActivity(this,13,new Intent(this,MainActivity.class).putExtra("open_device",true),PendingIntent.FLAG_UPDATE_CURRENT|PendingIntent.FLAG_IMMUTABLE);
        PendingIntent stop=PendingIntent.getService(this,14,new Intent(this,JwdService.class).setAction("disconnect"),PendingIntent.FLAG_UPDATE_CURRENT|PendingIntent.FLAG_IMMUTABLE);
        return new Notification.Builder(this,"jwd").setSmallIcon(R.drawable.ic_app).setContentTitle(UiLocale.text(this,"Teno · Recorder")).setContentText(UiLocale.text(this,text)).setContentIntent(open).setOngoing(true).addAction(new Notification.Action.Builder(null,UiLocale.text(this,"Disconnect"),stop).build()).build();
    }
    private void handle(Intent i)throws Exception{
        String action=i.getAction();if(action==null)return;
        boolean silently=action.equals("discover_silently");
        boolean reconnectRemembered=action.equals("reconnect_remembered");
        if(reconnectRemembered||silently){
            if(!signedIn()||i.getLongExtra("session_epoch",-1)!=sessionEpoch.get()||autoReconnectPaused()||connected||scanning||autoDiscovery||converting
                    ||receiver!=null||syncing||syncScheduled||!pending.isEmpty()||ownership.changing()
                    ||RecorderService.active||RecorderService.finishing)return;
            String remembered=store.recorderAddress();
            if(adapter==null||!adapter.isEnabled())return;
            if(silently){
                captureConnectionSession();
                silentDiscovery=true;
                if(!BluetoothAdapter.checkBluetoothAddress(remembered)){scan(false);return;}
                scanAfterDirectFailure=true;
            }else if(!BluetoothAdapter.checkBluetoothAddress(remembered))return;
            i.putExtra("address",remembered).putExtra("name",store.recorderName());
            action="connect";
        }
        if(!Arrays.asList("disconnect","stop","cancel").contains(action)){
            if(!signedIn()||i.getLongExtra("session_epoch",sessionEpoch.get())!=sessionEpoch.get())throw new IOException("Sign in to connect your recorder.");
            if(Arrays.asList("scan","scan_compat","connect","probe","ownership_operation").contains(action))captureConnectionSession();
        }
        if(action.equals("ownership_register")){
            if(!sessionCurrent()||!authorized||!connected||!gattVerified||!"authorized".equals(ownership.state)
                    ||!pending.isEmpty()||syncing||converting||receiver!=null||recordState!=0||RecorderService.active||RecorderService.finishing)
                throw new IOException("Finish recording and syncing before registering this recorder.");
            readIdentity("register_identity");return;
        }
        if(action.equals("ownership_claim")){if(!connected||!hardwareReadOnLink||!pending.isEmpty())throw new IOException("Confirm the connected recorder first.");ownership.claim(i.getStringExtra("original_key")==null?"":i.getStringExtra("original_key"),i.getBooleanExtra("confirm",false));return;}
        if(action.equals("ownership_identity_compat")){
            if(!sessionCurrent()||!connected||!gattVerified||authorized||!pending.isEmpty()||!i.getBooleanExtra("confirm",false)
                    ||compatibilityToken.isEmpty()||!compatibilityToken.equals(i.getStringExtra("compat_token"))
                    ||!address.equals(i.getStringExtra("address")))throw new IOException("Confirm the connected recorder first.");
            String selected=i.getStringExtra("selected_hardware_id");
            if(selected!=null&&!selected.isEmpty()&&(!selected.equals(selectedForPairing)||selectionEpoch!=connectionEpoch||!connectionOwner.equals(selectionOwner)))
                throw new IOException("Confirm the connected recorder first.");
            ownership.compatibility(address,deviceName,selected);clearCompatibilityOffer();publish();return;
        }
        if(action.equals("ownership_select")){
            if(recordState>0||converting||receiver!=null||syncing)throw new IOException("Finish recording and syncing before switching recorders.");
            clearCompatibilityOffer();
            ownership.cancel();ownershipReconnect=false;ble.close();connected=false;authorized=false;pending="";operation++;
            selectedForPairing=RecorderOwnership.canonical(i.getStringExtra("hardware_id"));selectionOwner=store.scope();selectionEpoch=sessionEpoch.get();
            store.selectRecorder(selectedForPairing);message="Recorder selected";publish();return;
        }
        if(action.equals("ownership_operation")){
            if(recordState>0||converting||receiver!=null||syncing||RecorderService.active||RecorderService.finishing)throw new IOException("Finish recording and syncing before transferring this recorder.");
            deferSync=true;ownership.start(i.getStringExtra("operation_id"));return;
        }
        if(action.equals("prepare_recording")){deferSync=true;resetSync();publish();return;}
        if(action.equals("resume_sync")){deferSync=false;if(authorized&&recordState==0&&pending.isEmpty()&&receiver==null&&!converting)startSync();return;}
        if(action.equals("disconnect")||action.equals("unpair")){
            handler.removeCallbacks(recoveryWake);recoveryStage="";transferTasks.clear();
            boolean unpair=action.equals("unpair");
            if(converting)throw new IOException("Wait for the decoded file to finish saving before disconnecting");
            if(unpair&&(recordState>0||syncing||syncScheduled||receiver!=null||!pending.isEmpty()||ownership.changing()))
                throw new IOException("Finish recording and syncing before removing this recorder.");
            if(unpair)store.removeLocalRecorder();
            if(i.getBooleanExtra("manual",true))pauseAutoReconnect();
            silentDiscovery=false;scanAfterDirectFailure=false;
            boolean wasRecording=recordState>0;
            cancelAutomaticConnection();clearCompatibilityOffer();selectedForPairing="";ownership.cancel();ownershipReconnect=false;
            releaseRecordingWake();stopScan();abortTransfer();resetSync();ble.close();
            connected=false;authorized=false;recordState=-1;pending="";operation++;
            if(unpair){address="";deviceName="";found.clear();files.clear();}
            message=unpair?"Recorder removed":wasRecording?"Disconnected. Check the recorder: it may still be recording.":"Disconnected";
            publish();stopSelf();return;
        }
        if(action.equals("scan")||action.equals("scan_compat")){
            silentDiscovery=false;scanAfterDirectFailure=false;
            autoReconnectPausedEpoch=-1;scan(action.equals("scan_compat"));return;
        }
        if(action.equals("probe")){
            if(!i.getBooleanExtra("automatic",false)){silentDiscovery=false;scanAfterDirectFailure=false;cancelAutomaticConnection();}
            if(connected||converting||receiver!=null||!pending.isEmpty())throw new IOException("Disconnect the current device or wait for verification to finish");
            String candidate=i.getStringExtra("address");if(!BluetoothAdapter.checkBluetoothAddress(candidate))throw new IOException("Invalid Bluetooth address");
            if(adapter==null||!adapter.isEnabled())throw new IOException("Turn on Bluetooth");
            ownership.connectionAttempt();stopScan();address=candidate;deviceName=i.getStringExtra("name");if(deviceName==null)deviceName="Unnamed device";
            pairingRequested=false;pairingVariant=-1;pairingStage="";gattVerified=false;connectionStage="connecting";
            authorized=false;recordState=-1;firmware="";battery="Not received";capacity="";dirs.clear();files.clear();directory="";
            begin("probe","Verifying recorder protocol",27000);log("Checking device services");ble.probe(adapter.getRemoteDevice(address));publish();return;
        }
        if(action.equals("connect")){
            if(!reconnectRemembered&&!silently&&!i.getBooleanExtra("automatic",false)){
                silentDiscovery=false;scanAfterDirectFailure=false;autoReconnectPausedEpoch=-1;
            }
            if(!i.getBooleanExtra("automatic",false))cancelAutomaticConnection();
            if(converting||receiver!=null)throw new IOException("Finish or cancel the current transfer first");
            JSONObject chosen=found.get(i.getStringExtra("address"));
            manualVerifiedSelection=!i.getBooleanExtra("automatic",false)&&chosen!=null&&"verified".equals(chosen.optString("gatt_status"));
            String original=i.getStringExtra("original_key");
            if(original!=null&&(!manualVerifiedSelection||!JwdProtocol.validKey(original)||!chosen.optBoolean("key_rejected")))
                throw new IOException("Check the recorder service and its original key first.");
            originalForConnection=original==null?"":original;
            ownership.connectionAttempt();lastDraft="";syncTarget="";
            stopScan();ble.close();abortTransfer();resetSync();deferSync=i.getBooleanExtra("defer_sync",false);operation++;pending="";authorized=false;connected=false;recordState=-1;recordName="";firmware="";capacity="";battery="Not received";dirs.clear();files.clear();directory="";
            address=i.getStringExtra("address");deviceName=i.getStringExtra("name");if(deviceName==null)deviceName="JWD recorder";
            transferTasks.clear();for(RecorderSyncTask t:RecorderSyncTask.pending(store.folder(),address))transferTasks.put(t.meta,t);
            recoveryStage=transferTasks.isEmpty()?"":"waiting_device";
            pairingRequested=false;pairingVariant=-1;pairingStage="";gattVerified=false;connectionStage="connecting";
            if(!BluetoothAdapter.checkBluetoothAddress(address))throw new IOException("Invalid Bluetooth address");
            if(adapter==null||!adapter.isEnabled())throw new IOException("Turn on Bluetooth");
            begin("connect","Connecting automatically",27000);log("Connecting recorder");ble.connect(adapter.getRemoteDevice(address));handler.postDelayed(()->{if(deferSync){deferSync=false;if(authorized&&recordState==0&&pending.isEmpty())try{startSync();}catch(Exception e){syncFailed(e.getMessage());}}},45000);publish();return;
        }
        if(!authorized||ownership.blocked())throw new IOException("Connect and authorize the recorder first");
        if(action.equals("cancel"))return; // The legacy bridge action no longer pauses automatic transfers.
        if(converting||receiver!=null||!pending.isEmpty())throw new IOException("Recorder busy. Wait for the current action to finish.");
        switch(action){
            case "sync":
                for(RecorderSyncTask item:transferTasks.values())if(item.retryAt>0){item.retryAt=0;item.save();}
                handler.removeCallbacks(recoveryWake);deferSync=false;
                try{startSync(store.workspaceFolder());}catch(Exception e){syncFailed(e.getMessage());throw e;}
                break;
            case "refresh": refresh();break;
            case "files":
                if(recordState!=0)throw new IOException("Stop recording and refresh device status first");
                directory=JwdProtocol.part(i.getStringExtra("dir"));files.clear();begin("files","Loading device files",20000);ble.send("APP&LIST&"+directory);break;
            case "start":
                if(recordState!=0)throw new IOException("Device status is unknown. Refresh it first.");
                if(RecorderService.active||RecorderService.finishing)throw new IOException("Finish the phone recording first.");
                resetSync();deferSync=false;lastDraft="";syncTarget="";store.pendingDeviceRecord(address,"");
                startFolder = store.workspaceFolder();
                begin("start","Waiting for recording to start",15000);ble.send("APP&STA");break;
            case "stop":
                if(recordState!=1&&recordState!=2)throw new IOException("Recording has not been confirmed. Refresh device status.");
                begin("stop","Waiting for the recorder to stop and save",15000);ble.send("APP&STO");break;
            case "pause":
                if(recordState!=1)throw new IOException("Recording has not been confirmed. Refresh device status.");
                begin("pause","Waiting for the recorder to pause",15000);ble.send("APP&PAU");break;
            case "resume":
                if(recordState!=2)throw new IOException("A paused recording has not been confirmed.");
                begin("resume","Waiting for the recorder to resume",15000);ble.send("APP&RESU");break;
            case "download": download(i);break;
        }
        publish();
    }
    private void scan(boolean compatibility)throws Exception{
        if(connected||converting||!pending.isEmpty())throw new IOException("Disconnect the current device or wait for verification to finish");
        if(adapter==null)throw new IOException("Bluetooth is unavailable");if(!adapter.isEnabled())throw new IOException("Turn on Bluetooth first");
        stopScan();cancelAutomaticConnection();found.clear();
        if(Build.VERSION.SDK_INT<31&&android.provider.Settings.Secure.getInt(getContentResolver(),
                android.provider.Settings.Secure.LOCATION_MODE,0)==0)
            throw new IOException("Turn on Location in Android settings to scan for nearby devices.");
        autoDiscovery=true;preferredRecorder=store.recorderAddress();scanning=true;compatibilityScanning=compatibility;
        connectionStage=compatibility?"sdk_discovery":"ble_scan";
        message=compatibility?"Compatibility scan · 15 seconds":"Searching for your JWD recorder";
        try{
            if(compatibility){
                if(!adapter.startDiscovery())throw new IOException("Device discovery could not start. Try again.");
            }else{
                scanner=adapter.getBluetoothLeScanner();
                if(scanner==null)throw new IOException("Bluetooth scanning is unavailable");
                currentScan=new DiscoveryCallback();
                scanner.startScan(null,new ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build(),currentScan);
            }
        }catch(Exception e){stopScan();cancelAutomaticConnection();throw e;}
        handler.postDelayed(scanStop,15000);publish();
    }
    private final Runnable scanStop=()->{if(autoDiscovery)selectAutomaticRecorder();else{stopScan();publish();}};
    private final Runnable probeDeadline=()->{
        if(!autoDiscovery||!autoProbing)return;
        ble.close();done("probe");cancelAutomaticConnection();
        connectionStage="scan_complete";message="Nearby devices found. Check the recorder service.";publish();finishSilentDiscovery();
    };
    private void cancelAutomaticConnection(){
        handler.removeCallbacks(probeDeadline);
        autoDiscovery=false;autoProbing=false;autoQueue.clear();autoTried.clear();verifiedCandidate="";
    }
    private void finishSilentDiscovery(){
        if(!silentDiscovery)return;
        silentDiscovery=false;scanAfterDirectFailure=false;
        // Keep checked candidates in memory for explicit selection. With no candidates
        // the foreground service has no further work until the next discovery request.
        if(!connected&&!scanning&&pending.isEmpty())releaseIdleDiscovery();
    }
    private void releaseIdleDiscovery(){
        if(serviceStartId==0||!foreground)return;
        foreground=false;
        stopForeground(STOP_FOREGROUND_REMOVE);
        if(found.isEmpty())stopSelfResult(serviceStartId);
    }
    private boolean fallbackToScan(){
        if(!scanAfterDirectFailure||!sessionCurrent()||autoReconnectPaused())return false;
        scanAfterDirectFailure=false;
        try{scan(false);}catch(Exception e){problem(e.getMessage());finishSilentDiscovery();}
        return true;
    }
    private void selectAutomaticRecorder(){
        if(!sessionCurrent()||!autoDiscovery||autoProbing||!scanning)return;
        stopScan();autoQueue.clear();
        ArrayList<JSONObject> sorted=new ArrayList<>(found.values());
        sorted.sort(Comparator.comparing((JSONObject row)->!row.optBoolean("jwd"))
                .thenComparing((a,b)->Integer.compare(b.optInt("rssi",-200),a.optInt("rssi",-200))));
        if(!preferredRecorder.isEmpty()){
            if(found.containsKey(preferredRecorder))autoQueue.add(preferredRecorder);
        }else{
            for(JSONObject item:sorted){
                String id=item.optString("address");
                if(!store.excludedFromDiscovery(id)&&(item.optBoolean("jwd")||item.optBoolean("name_match")||JwdProtocol.candidateName(item.optString("name"))))autoQueue.add(id);
            }
        }
        handler.postDelayed(probeDeadline,55000);
        nextAutomaticProbe();
    }
    private void nextAutomaticProbe(){
        if(!sessionCurrent()||!autoDiscovery||destroyed)return;
        while(!autoQueue.isEmpty()){
            String id=autoQueue.removeFirst();if(!autoTried.add(id))continue;
            JSONObject item=found.get(id);if(item==null)continue;
            try{
                autoProbing=true;
                handle(new Intent().setAction("probe").putExtra("address",id).putExtra("name",item.optString("name","JWD recorder")).putExtra("automatic",true));
                return;
            }catch(Exception e){autoProbing=false;}
        }
        handler.removeCallbacks(probeDeadline);
        autoDiscovery=false;
        if(!verifiedCandidate.isEmpty()){
            String selected=verifiedCandidate;verifiedCandidate="";
            try{handle(new Intent().setAction("connect").putExtra("address",selected)
                    .putExtra("name",found.get(selected).optString("name","JWD recorder")).putExtra("automatic",true));}
            catch(Exception e){problem(e.getMessage());finishSilentDiscovery();}
            return;
        }
        connectionStage="scan_complete";
        if(!found.isEmpty()&&autoTried.isEmpty())message="Nearby devices found. Check the recorder service.";
        else if(!autoTried.isEmpty()&&found.get(address)!=null&&!found.get(address).optString("probe_error").isEmpty())
            message=found.get(address).optString("probe_error");
        else message=preferredRecorder.isEmpty()?"No JWD recorder found. Wake your recorder and try again.":"Your last recorder is unavailable. Wake it up and try again.";
        publish();finishSilentDiscovery();
    }
    private void automaticProbeFinished(boolean matches){
        if(!sessionCurrent()||!autoDiscovery||!autoProbing)return;
        autoProbing=false;
        if(matches&&!verifiedCandidate.isEmpty()){
            cancelAutomaticConnection();connectionStage="scan_complete";
            message="Nearby devices found. Check the recorder service.";publish();finishSilentDiscovery();return;
        }
        if(matches)verifiedCandidate=address;
        nextAutomaticProbe();
    }
    private final class DiscoveryCallback extends ScanCallback{
        @Override public void onScanResult(int type,ScanResult result){handler.post(()->{
            if(this!=currentScan||!scanning||result==null||!sessionCurrent())return;try{
                BluetoothDevice d=result.getDevice();String name=result.getScanRecord()==null?null:result.getScanRecord().getDeviceName();
                boolean match=result.getScanRecord()!=null&&result.getScanRecord().getServiceUuids()!=null&&result.getScanRecord().getServiceUuids().contains(new ParcelUuid(JwdProtocol.SERVICE));
                recordFound(d,name,result.getRssi(),match,"ble_advertisement");
            }catch(SecurityException e){scanFailed("Allow Nearby devices permission in Android settings.");}
        });}
        @Override public void onBatchScanResults(List<ScanResult> results){for(ScanResult result:results)onScanResult(0,result);}
        @Override public void onScanFailed(int code){handler.post(()->{if(this==currentScan)scanFailed("Bluetooth scan failed ("+code+"). Try again.");});}
    }
    private void scanFailed(String reason){stopScan();cancelAutomaticConnection();problem(reason);finishSilentDiscovery();}
    private void recordFound(BluetoothDevice d,String name,int rssi,boolean match,String source){try{
        JSONObject previous=found.get(d.getAddress());if(name==null||name.isEmpty())name=d.getName();
        if((name==null||name.isEmpty())&&previous!=null)name=previous.optString("name",null);
        if(name==null||name.isEmpty())name="Unnamed Bluetooth device";
        // Scan responses may omit UUIDs present in an earlier advertisement. Keep that evidence.
        match=match||previous!=null&&previous.optBoolean("jwd");boolean candidate=JwdProtocol.candidateName(name)||previous!=null&&previous.optBoolean("name_match")||d.getAddress().equals(preferredRecorder);
        if(found.size()>=100&&previous==null){
            if(!match&&!candidate)return;String remove=null;for(Map.Entry<String,JSONObject> item:found.entrySet())if(!item.getValue().optBoolean("jwd")&&!item.getValue().optBoolean("name_match")){remove=item.getKey();break;}
            if(remove==null)return;found.remove(remove);
        }
        if(rssi==127)rssi=-200;
        if(previous!=null&&name.equals(previous.optString("name"))&&match==previous.optBoolean("jwd")
                &&candidate==previous.optBoolean("name_match")&&Math.abs(rssi-previous.optInt("rssi",-200))<8)return;
        found.put(d.getAddress(),new JSONObject().put("name",name).put("address",d.getAddress()).put("rssi",rssi).put("jwd",match).put("name_match",candidate).put("scan_source",source).put("gatt_status","unknown"));publish();
    }catch(SecurityException e){scanFailed("Allow Nearby devices permission in Android settings.");}catch(JSONException ignored){}}
    private void stopScan(){handler.removeCallbacks(scanStop);boolean cancelDiscovery=compatibilityScanning;scanning=false;compatibilityScanning=false;if(scanner!=null&&currentScan!=null)try{scanner.stopScan(currentScan);}catch(Exception ignored){}scanner=null;currentScan=null;if(cancelDiscovery&&adapter!=null)try{adapter.cancelDiscovery();}catch(Exception ignored){}}
    @Override public void stage(String stage){
        connectionStage=stage;if(stage.equals("jwd_service_verified"))gattVerified=true;
        String label;
        switch(stage){case "discovering_services":label="Checking device services";break;case "jwd_service_verified":label="Recording service verified";break;case "requesting_mtu":label="Negotiating Bluetooth data size";break;case "subscribing_audio":label="Enabling audio notifications";break;case "subscribing_commands":label="Enabling command notifications";break;default:label="Bluetooth channels ready";}
        if(!pairingRequested)message=label;log(label);publish();
    }
    @Override public void serviceChecked(boolean matches,String reason){
        done("probe");connected=false;authorized=false;recordState=-1;
        rememberProbe(matches?"verified":"unsupported",matches?"":reason);
        message=reason;log(reason);publish();automaticProbeFinished(matches);
    }
    private void rememberProbe(String status,String reason){
        JSONObject item=found.get(address);
        if(item!=null)try{item.put("gatt_status",status).put("probe_error",reason);}catch(JSONException ignored){}
    }
    @Override public void ready(){
        if(!sessionCurrent()||!gattVerified){ble.close();return;}
        scanAfterDirectFailure=false;
        linkGeneration++;cleanupBlocked=false;
        clearCompatibilityOffer();hardwareReadOnLink=false;connected=true;
        if(!found.containsKey(address))try{found.put(address,new JSONObject().put("address",address).put("name",deviceName));}catch(JSONException ignored){}
        rememberProbe("verified","");
        if(ownership.operationMatches(address)){
            begin("operation_auth","Authorizing recorder",15000);
            long attempt=operation;
            handler.postDelayed(()->{
                if(sessionCurrent()&&connected&&operation==attempt&&pending.equals("operation_auth"))
                    try{ownership.operationAuthorization();}catch(Exception e){ownership.fail(e.getMessage());}
            },1000);
        }else if(ownership.pendingOperation()){
            readIdentity("identity");
        }else{
            connectionStage="authorizing";
            begin("account_authorization","Connected. Checking device key…",30000);
            long attempt=operation;
            String original=originalForConnection;originalForConnection="";
            handler.postDelayed(()->{
                if(!sessionCurrent()||!connected||operation!=attempt||!pending.equals("account_authorization"))return;
                try{ownership.authorizeDaily(address,deviceName,original);}
                catch(Exception e){ownership.fail(e.getMessage());}
            },1000);
        }
    }
    private void readIdentity(String phase){
        connectionStage="hardware_identity";
        begin(phase,"Reading recorder identity",12000);
        final long attempt=operation;
        for(long delay:new long[]{1000,5000})handler.postDelayed(()->{
            if(!destroyed&&sessionCurrent()&&connected&&operation==attempt&&phase.equals(pending)){
                try{ble.send("APP&MAC");}catch(Exception e){closed(e.getMessage());ble.close();}
            }
        },delay);
        publish();
    }
    private void clearCompatibilityOffer(){
        compatibilityToken="";
        JSONObject row=found.get(address);
        if(row!=null){row.remove("identity_timeout");row.remove("compat_token");row.remove("cached_hardware_id");row.remove("operation_compat");}
    }
    private void offerCompatibility(){
        JSONObject row=found.get(address);
        if(!connected||!gattVerified||!sessionCurrent()){
            ownership.fail(IDENTITY_TIMEOUT);return;
        }
        try{
            compatibilityToken=UUID.randomUUID().toString();
            if(row==null){row=new JSONObject().put("address",address).put("name",deviceName);found.put(address,row);}
            row.put("gatt_status","verified").put("identity_timeout",true).put("compat_token",compatibilityToken).put("operation_compat",ownership.pendingOperation());
            JSONObject cached=store.recorderIdentity(address);
            String known=cached.optString("hardware_id");
            if(!known.isEmpty())row.put("cached_hardware_id",RecorderOwnership.canonical(known));
            connectionStage="identity_confirmation";message=IDENTITY_TIMEOUT;log(message);publish();
        }catch(Exception e){clearCompatibilityOffer();ownership.fail(e.getMessage());}
    }
    private void reconnectOwnership(){
        if(!sessionCurrent())return;
        ownershipReconnect=false;ble.close();connected=false;authorized=false;recordState=-1;pending="";operation++;
        long epoch=connectionEpoch;
        handler.postDelayed(()->{if(!sessionCurrent()||epoch!=connectionEpoch)return;try{begin("connect","Reconnecting to verify authorization",27000);ble.connect(adapter.getRemoteDevice(address));}catch(Exception e){problem(e.getMessage());}},700);
    }
    private void nextOwnershipDirectory()throws Exception{
        if(!ownershipInventory)return;
        if(recordState!=0){ownershipInventory=false;throw new IOException("Stop recording before changing recorder ownership.");}
        if(inventoryDirectory<dirs.size()){directory=dirs.get(inventoryDirectory++);files.clear();begin("files","Verifying card files",20000);ble.send("APP&LIST&"+directory);}
        else{ownershipInventory=false;ownershipReading=true;nextOwnershipFile();}
    }
    private void nextOwnershipFile()throws Exception{
        if(!sessionCurrent()||recordState!=0)throw new IOException("Stop recording before changing recorder ownership.");
        if(inventoryFiles.isEmpty()){ownershipReading=false;ownership.inventory(inventoryEntries);return;}
        JSONObject file=inventoryFiles.removeFirst();downloadFile(file.getString("dir"),file.getString("name"),file.getLong("seconds"));
    }
    @Override public void closed(String reason){
        originalForConnection="";clearCompatibilityOffer();
        if(pending.equals("probe"))rememberProbe("failed",reason);
        if(ownershipReconnect&&sessionCurrent()){ownershipReconnect=false;reconnectOwnership();return;}
        ownershipInventory=false;ownershipReading=false;ownership.disconnected();
        releaseRecordingWake();
        if(checkpoint!=null || !transferTasks.isEmpty()){
            if(checkpoint!=null)try{checkpoint.retry(false);}catch(IOException e){log(e.getMessage());}
            resetSync();recoveryStage="waiting_device";wakeRecovery(2000);
        }else if(syncing||syncScheduled||receiver!=null||pending.equals("download"))syncFailed(reason);
        abortTransfer();connected=false;authorized=false;recordState=-1;pending="";operation++;
        if(autoProbing){autoProbing=false;nextAutomaticProbe();return;}
        if(fallbackToScan())return;
        message=(pairingRequested?"Android requested a PIN. Cancel the prompt and export diagnostics. ":"")+reason;log(reason);publish();finishSilentDiscovery();
    }
    private void begin(String kind,String text,long timeout){
        pending=kind;message=text;long generation=++operation;
        handler.postDelayed(()->{
            if(generation!=operation||pending.isEmpty()||destroyed)return;
            if(pending.equals("delete")){finishCleanup(false,true);return;}
            if(pending.equals("download")){transferFailed("Recorder transfer did not start",requestedOffset>0);return;}
            String old=pending;pending="";message="Recorder did not confirm the action ("+old+"). Refresh device status or reconnect.";
            if(old.equals("register_identity")){
                connectionStage="gatt_ready";message=REGISTRATION_UNAVAILABLE;log(message);publish();return;
            }
            if(old.equals("identity")){offerCompatibility();return;}
            if(old.equals("auth")&&ownership.authorizingDaily())message="Recorder authorization timed out. Check the original key.";
            if(old.equals("account_authorization")){ownership.fail("Recorder authorization timed out. Check the original key.");return;}
            if(old.equals("verified_identity")){ownership.fail("The recorder did not return its hardware ID after authorization.");return;}
            if(old.equals("probe"))rememberProbe("failed",message);
            if(ownership.changing()){ownershipInventory=false;ownershipReading=false;ownershipReconnect=false;ownership.fail(message);return;}
            if(syncing)syncFailed(message);
            if(old.equals("auth")||old.equals("identity")||old.equals("rotate")||old.equals("start")||old.equals("stop")||old.equals("probe")||old.equals("connect")){ownershipReconnect=false;releaseRecordingWake();ble.close();authorized=false;connected=false;recordState=-1;}
            if(old.equals("connect")&&fallbackToScan())return;
            log(message);publish();if(old.equals("probe"))automaticProbeFinished(false);else finishSilentDiscovery();
        },timeout);
    }
    private void done(String kind){if(pending.equals(kind)){pending="";operation++;}}
    private void refresh()throws Exception{
        dirs.clear();files.clear();directory="";begin("dirs","Loading device status and folders",25000);
        ble.send("APP&FW");ble.send("APP&BAT");ble.send("APP&SPACE");ble.send("APP&RT");ble.send("APP&LIST_DIRS");
    }
    @Override public void command(byte[] data){
        if(!sessionCurrent())return;
        try{for(String value:JwdProtocol.replies(data))if(!value.isEmpty())reply(value.trim());}
        catch(Exception e){if(receiver!=null||pending.equals("download"))transferFailed("Invalid device response: "+e.getMessage());else if(ownership.changing()){ownershipInventory=false;ownershipReading=false;ownership.fail(e.getMessage());}else{if(syncing)syncFailed(e.getMessage());problem("Invalid device response: "+e.getMessage());}}
    }
    private void reply(String value)throws Exception{
        String[] p=value.split("&",-1);if(p.length<2)return;String type=p[1];
        if(type.equals("MAC")&&(pending.equals("identity")||pending.equals("register_identity")||pending.equals("verified_identity")||!compatibilityToken.isEmpty())){
            if(p.length!=3&&!(p.length==4&&p[3].isEmpty()))return;
            String actual;
            try{actual=RecorderOwnership.canonical(p[2]);}catch(IOException invalid){return;}
            hardwareReadOnLink=true;
            boolean afterAuthorization=pending.equals("verified_identity"),registration=pending.equals("register_identity");
            clearCompatibilityOffer();done(pending);
            if(afterAuthorization)ownership.confirmIdentity(actual);
            else ownership.identity(actual,address,deviceName,registration||manualVerifiedSelection);
            publish();return;
        }
        if(type.equals("SK")){
            if(!sessionCurrent())return;
            if(p.length<3)return;
            if(p[2].equals("OK")&&pending.equals("auth")){
                done("auth");if(found.containsKey(address))found.get(address).put("key_rejected",false);ownership.accepted();
            }else if(p[2].equals("ERR")&&pending.equals("auth")){done("auth");if(found.containsKey(address))found.get(address).put("key_rejected",ownership.authorizingDaily());if(silentDiscovery&&ownership.authorizingDaily())pauseAutoReconnect();abortTransfer();ble.close();connected=false;authorized=false;ownership.rejected();}
            publish();return;
        }
        if(!authorized)return;
        switch(type){
            case "FW":if(p.length>2)firmware=p[2];break;
            case "BAT":if(p.length>2){int level=Integer.parseInt(p[2]);battery=(level>=0&&level<=100?level+"%":"Battery not received")+(p.length>3&&p[3].equals("F")?" · Fully charged":(p.length>3&&p[3].equals("C")||level==200)?" · Charging":"");}break;
            case "SPA":if(p.length>3)capacity="Available: "+p[2]+" / "+p[3]+" MB";break;
            case "RT":
                if(p.length==3&&p[2].equals("0")){stopped();}
                else if(p.length>=4&&!(recordState==2&&p[2].equals(recordName))){recording(p[2],Long.parseLong(p[3]));}break;
            case "STE":if(p.length>2){if(Integer.parseInt(p[2])==1)recordState=1;else stopped();}break;
            case "STA":if(p.length>2){recording(p[2],0);done("start");message="Recorder is recording";log("Recording start confirmed");}break;
            case "PAUSE":
                if(recordState==1){recordState=2;recordPausedAt=SystemClock.elapsedRealtime();}
                done("pause");message="Recording paused";break;
            case "RESUME":
                if(recordState==2){recordPausedTotal+=SystemClock.elapsedRealtime()-recordPausedAt;recordPausedAt=0;recordState=1;}
                done("resume");message="Recorder is recording";break;
            case "STO":stopped();done("stop");message="Saved on recorder · Syncing to this phone";log("Recording stop confirmed");scheduleSync();break;
            case "AUTO":if(p.length>2&&p[2].equals("STO")){stopped();scheduleSync();}else if(p.length>3&&p[2].equals("STA"))recording(p[3],0);break;
            case "DISK":case "REC":if(value.endsWith("&ERR")){pending="";operation++;recordState=-1;problem(type.equals("DISK")?"Recorder storage is full":"The recorder reported an audio error");}break;
            case "DIRS":if(pending.equals("dirs")&&p.length>2){String dir=JwdProtocol.part(p[2]);if(!dirs.contains(dir))dirs.add(dir);}break;
            case "DIRS_SUM":if(pending.equals("dirs")&&p.length>2){int total=Integer.parseInt(p[2]);done("dirs");if(total!=dirs.size()){dirs.clear();throw new IOException("Folder list is incomplete. Refresh it.");}Collections.sort(dirs,Collections.reverseOrder());message="Recorder connected · "+dirs.size()+" folders";if(ownershipInventory)nextOwnershipDirectory();else if(syncing)nextSyncDirectory();else if(!deferSync)scheduleSync();}break;
            case "F":if(pending.equals("files")&&p.length>=5&&directory.equals(p[2])){String name=JwdProtocol.part(p[3]);boolean exists=false;for(JSONObject file:files)if(file.optString("name").equals(name))exists=true;if(!exists)files.add(new JSONObject().put("name",name).put("seconds",Long.parseLong(p[4])));}break;
            case "LIST":if(pending.equals("files")&&p.length>2){int total=Integer.parseInt(p[2]);done("files");if(total!=files.size()){files.clear();throw new IOException("File list is incomplete. Load it again.");}Collections.sort(files,(a,b)->b.optString("name").compareTo(a.optString("name")));message="Loaded "+files.size()+" recordings";if(ownershipInventory){for(JSONObject file:files)inventoryFiles.add(new JSONObject(file.toString()).put("dir",directory));nextOwnershipDirectory();}else if(syncing){for(JSONObject file:files){
                    String name=file.getString("name");long seconds=file.getLong("seconds");
                    if(store.deviceRecordSynced(address,directory,name,seconds))continue;
                    RecorderSyncTask item=task(directory,name,seconds,syncFolder);
                    if(item.retryAt<=System.currentTimeMillis())syncFiles.add(new JSONObject(file.toString()).put("dir",directory));
                    else if(deferredUntil==0||item.retryAt<deferredUntil)deferredUntil=item.retryAt;
                }nextSyncDirectory();}}break;
            case "C":
            case "U":
                if(p.length<3)break;
                if(p[2].equals("ERR")){
                    if(receiver!=null||pending.equals("download"))transferFailed("Recorder stopped sending data",requestedOffset>0);
                    break;
                }
                if(pending.equals("download")){
                    long len=Long.parseLong(p[2]), start=0;
                    if(type.equals("C")){
                        if(checkpoint==null||requestedOffset==0)break;
                        if(len!=checkpoint.total&&len!=requestedOffset&&len!=checkpoint.total-requestedOffset){transferFailed("Unexpected resume header",true);break;}
                        len=checkpoint.total;start=requestedOffset;
                    }
                    if(len<=0)throw new IOException("Invalid recorder file length");
                    if(checkpoint!=null){
                        if(checkpoint.total>0&&checkpoint.total!=len)checkpoint.fullRead=true;
                        checkpoint.total=len;checkpoint.save();raw=checkpoint.part();
                    }
                    if(len>(raw.getParentFile().getUsableSpace()-10485760)/10)throw new IOException("Not enough phone storage to receive and decode this file");
                    receiver=new JwdProtocol.Receiver(raw,len,start,checkpoint==null||checkpoint.fullRead);
                    endSeen=false;done("download");lastData=SystemClock.elapsedRealtime();
                    recoveryStage=receiver.cursor()<receiver.received()?"recovering":"";
                    message="Receiving audio over Bluetooth";wake.acquire(65*60*1000L);handler.removeCallbacks(transferWatch);handler.postDelayed(transferWatch,1000);
                }break;
            case "D":
                if(pending.equals("delete")){
                    int result=JwdProtocol.deleteResult(value);
                    if(result!=0)finishCleanup(result>0,false);
                }
                break;
            case "OFF":if(receiver!=null){
                try{receiver.end(p.length>2?p[2]:"");}catch(IOException invalid){transferFailed(invalid.getMessage(),true);break;}
                if(!endSeen)lastData=SystemClock.elapsedRealtime();
                endSeen=true;maybeFinish();
            }break;
            case "SHUT":if(receiver!=null||pending.equals("download"))transferFailed("Recorder stopped sending data");break;
        }
        publish();
    }
    private void recording(String name,long seconds) throws JSONException {
        if(receiver!=null||pending.equals("download")){
            abortTransfer();done("download");recoveryStage="waiting_device";
        }
        if (pending.equals("start") && !name.isEmpty()) {
            String confirmedStart = seconds >= 0 && seconds <= 15
                ? java.time.Instant.now().minusSeconds(seconds).toString() : null;
            store.rememberRecorderStart(address,name,startFolder,confirmedStart);
        }
        if(!name.equals(recordName)){lastDraft="";syncTarget=name;store.pendingDeviceRecord(address,name);syncError="";}
        resetSync();
        recordState=1;recordName=name;recordStart=SystemClock.elapsedRealtime()-Math.max(0,seconds)*1000;recordPausedAt=0;recordPausedTotal=0;
    }
    private void stopped(){
        boolean wasRecording=recordState==1||recordState==2;
        if(!recordName.isEmpty()){syncTarget=recordName;store.pendingDeviceRecord(address,recordName);}
        releaseRecordingWake();recordState=0;recordName="";
        if(wasRecording)scheduleSync();
    }
    private void resetSync(){
        if(pending.equals("delete")){
            // The reply does not identify the file. Ignore it until a new link is verified.
            done("delete");cleanupBlocked=true;cleanupFailed=true;
        }
        syncing=false;syncScheduled=false;handler.removeCallbacks(syncLater);syncFiles.clear();syncDirectory=0;syncRetry=0;syncError="";
    }
    private void syncFailed(String error){resetSync();syncError=error==null?"Reconnect to sync the recording.":error;}
    private void scheduleSync(){scheduleSync(1500);}
    private void scheduleSync(long delay){
        syncScheduled=true;handler.removeCallbacks(syncLater);handler.postDelayed(syncLater,delay);
    }
    private final Runnable syncLater=()->{
        syncScheduled=false;
        if(sessionCurrent()&&authorized&&recordState==0&&!deferSync&&!syncing&&pending.isEmpty()&&receiver==null&&!converting){
            try{startSync();}catch(Exception e){syncFailed(e.getMessage());problem(e.getMessage());}
        }else publish();
    };
    private void startSync()throws Exception{ startSync(""); }
    private void startSync(String folder)throws Exception{
        if(!sessionCurrent()||ownership.blocked())return;
        if(recordState!=0||!pending.isEmpty()||receiver!=null||converting)return;
        syncScheduled=false;handler.removeCallbacks(syncLater);
        syncing=true;syncScope=store.scope();syncFolder=folder;syncError="";deferredUntil=0;cleanupFailed=false;syncFiles.clear();syncDirectory=0;refresh();publish();
    }
    private void nextSyncDirectory()throws Exception{
        if(!syncing||recordState!=0)return;
        if(!syncScope.equals(store.scope())){syncFailed("Sign in to the original account to continue syncing.");return;}
        if(syncDirectory<dirs.size()){
            directory=dirs.get(syncDirectory++);files.clear();begin("files","Checking for recordings to sync",20000);ble.send("APP&LIST&"+directory);return;
        }
        // Prioritize the just-stopped file, never substitute a different recording for it.
        syncFiles.sort((a,b)->Boolean.compare(matchesTarget(b.optString("name")),matchesTarget(a.optString("name"))));
        nextSyncFile();
    }
    private boolean matchesTarget(String name){return !syncTarget.isEmpty()&&(name.equals(syncTarget)||name.replaceFirst("\\.[^.]+$","").equals(syncTarget.replaceFirst("\\.[^.]+$","")));}
    private void nextSyncFile()throws Exception{
        if(!syncing||recordState!=0)return;
        if(!syncScope.equals(store.scope())){syncFailed("Account changed. Reconnect to sync.");return;}
        if(!syncFiles.isEmpty()){
            JSONObject file=syncFiles.remove(0);
            downloadFile(file.optString("dir"),file.optString("name"),file.optLong("seconds"));return;
        }
        syncing=false;
        if(deferredUntil>0){
            recoveryStage="waiting_retry";message="Waiting to retry";
            wakeRecovery(deferredUntil-System.currentTimeMillis());publish();return;
        }
        recoveryStage="";
        if(!syncTarget.isEmpty()&&lastDraft.isEmpty()){
            if(syncRetry++<2){message="Waiting for the recorder to finish saving…";scheduleSync(3000);}
            else{syncError="The saved file is not available yet. Retry sync or check Device recordings.";message=syncError;}
        }else{syncRetry=0;message=cleanupFailed?CLEANUP_FAILED:"Recordings synced · Local copies kept";}
        publish();
    }
    private void releaseRecordingWake(){if(receiver==null&&!converting)releaseWake();}
    private void download(Intent i)throws Exception{
        if(store.scope().isEmpty()||store.token("access_token").isEmpty())throw new IOException("Sign in first. Imported recordings are saved to that account on this phone.");
        if(recordState!=0)throw new IOException("Stop recording and refresh device status first");
        String name=JwdProtocol.part(i.getStringExtra("file")),dir=JwdProtocol.part(i.getStringExtra("dir"));
        for(JSONObject f:files)if(directory.equals(dir)&&f.optString("name").equals(name)){
            downloadFile(dir,name,f.optLong("seconds"));return;
        }
        throw new IOException("Refresh the device file list");
    }
    private void downloadFile(String dir,String name,long seconds)throws Exception{
        if(store.scope().isEmpty())throw new IOException("Sign in before syncing to this phone.");
        downloadName=JwdProtocol.part(name);downloadDir=JwdProtocol.part(dir);downloadSeconds=seconds;downloadScope=store.scope();raw=new File(store.folder(),"jwd-"+UUID.randomUUID()+".raw");
        downloadFolder=syncing ? syncFolder : store.workspaceFolder();
        requestedOffset=0;recoveryStage="";
        if(!ownershipReading){
            checkpoint=task(dir,name,seconds,downloadFolder);
            downloadFolder=checkpoint.folder;raw=checkpoint.part();requestedOffset=checkpoint.offset();
            if(raw.length()>0)recoveryStage="recovering";
        }
        begin("download","Waiting for transfer to start",60000);lastData=SystemClock.elapsedRealtime();
        handler.removeCallbacks(transferWatch);handler.postDelayed(transferWatch,1000);
        ble.send(requestedOffset>0 ? "APP&C&"+dir+"&"+name+"&"+requestedOffset : "APP&U&"+dir+"&"+name);
    }
    @Override public void audio(byte[] data){
        if(!sessionCurrent()||!authorized)return;
        if(receiver==null){
            if(pending.equals("download")&&checkpoint!=null)transferFailed("Recorder data arrived before the file header");
            return;
        }
        if(data.length==0)return;
        try{
            receiver.write(data);lastData=SystemClock.elapsedRealtime();
            recoveryStage=receiver.cursor()<receiver.received()?"recovering":receiver.cursor()==receiver.expected?"waiting_end":"";
            maybeFinish();if(lastData-lastPublish>400)publish();
        }catch(Exception e){transferFailed(e.getMessage(),true);}
    }
    private final Runnable transferWatch=new Runnable(){public void run(){
        if(receiver==null&&!pending.equals("download"))return;
        long idle=SystemClock.elapsedRealtime()-lastData;
        if(idle>=(receiver!=null&&endSeen?5000:60000)){
            transferFailed("Waiting for recorder",receiver==null&&requestedOffset>0);return;
        }
        if(idle>=30000&&!"waiting_end".equals(recoveryStage)){recoveryStage="waiting_data";publish();}
        handler.postDelayed(this,1000);
    }};
    private void maybeFinish()throws Exception{
        if(receiver==null||!receiver.complete())return;
        JwdProtocol.Receiver completed=receiver;completed.close();
        RecorderSyncTask completedTask=checkpoint;checkpoint=null;recoveryStage="";
        receiver=null;handler.removeCallbacks(transferWatch);converting=true;pending="";
        String identity=downloadScope,mac=address,dir=downloadDir,name=downloadName,knownHardware=ownership.syncIdentity();long seconds=downloadSeconds;File source=raw;raw=null;
        String destination = downloadFolder;
        long link=linkGeneration;
        message="File received. Verifying and decoding audio…";publish();
        decoder.execute(()->{
            try{
                if(!identity.equals(store.scope()))throw new IOException("The account changed. The original file was kept without adding it to another account.");
                JwdProtocol.VerifiedFile verified=completed.finish();
                String verification=verified.verification(), digest=verified.sha256();
                if(ownershipReading){
                    source.delete();handler.post(()->{converting=false;releaseWake();try{inventoryEntries.add(dir+"/"+name+"|"+seconds+"|"+digest);nextOwnershipFile();}catch(Exception e){ownership.fail(e.getMessage());}});return;
                }
                JSONObject draft=JwdAudio.importVerified(store,source,identity,mac,dir,name,seconds,verified,percent->handler.post(()->{if(!destroyed){message="Decoding audio "+percent+"%";publish();}}));
                if(!identity.equals(store.scope()))throw new IOException("The account changed. The original file was kept.");
                if (!draft.has("folder_id") && draft.optInt("upload_attempts") == 0 && draft.optString("recording_id").isEmpty()) {
                    JSONObject captured = store.recorderStart(mac,name);
                    draft.put("folder_id", captured.optString("folder_id",destination));
                    String started = captured.optString("recorded_at");
                    if (!started.isEmpty()) draft.put("recorded_at",started);
                }
                if(!knownHardware.isEmpty()&&draft.optInt("upload_attempts")==0&&draft.optString("recording_id").isEmpty()&&draft.optString("upload_client_id").isEmpty()){
                    draft.put("upload_client_id","jwd-"+JwdAudio.hash((knownHardware+"\n"+dir+"\n"+name+"\n"+digest).getBytes(StandardCharsets.UTF_8)));
                }
                draft.put("template_id",store.recorderTemplate("jwd:"+mac+"|"+name));store.generationOptions(draft,store.recorderOptions("jwd:"+mac+"|"+name));Store.save(source.getParentFile(),draft);
                store.clearRecorderStart(mac,name);
                String notes=store.recorderNotes(mac,name);if(!notes.isEmpty()){draft.put("notes",notes);Store.save(source.getParentFile(),draft);}
                String id=draft.getString("id");
                File savedAudio=new File(draft.getString("path"));
                long savedBytes=draft.optLong("jwd_saved_bytes");
                boolean savedForCleanup=store.deviceRecordSynced(identity,mac,dir,name,seconds,id)
                    &&savedBytes>0&&digest.equals(draft.optString("jwd_source_sha256"));
                try{if(identity.equals(store.scope()))UploadQueue.saved(this,draft);}catch(Exception ignored){/* The verified local draft remains available for manual retry. */}
                if(completedTask==null)source.delete();else completedTask.remove();
                handler.post(()->{
                    if(completedTask!=null)transferTasks.remove(completedTask.meta);
                    converting=false;releaseWake();
                    if(destroyed||!sessionCurrent()||!identity.equals(store.scope())||link!=linkGeneration||!mac.equals(address))return;
                    if(syncTarget.isEmpty()&&lastDraft.isEmpty()||matchesTarget(name)){
                        lastDraft=id;syncTarget="";store.pendingDeviceRecord(mac,"");
                    }
                    message="Saved on this phone"+(verification.equals("length_only")?" · Device checksum unavailable":" · Checksum verified");
                    log(message);
                    if(syncing&&authorized&&connected&&recordState==0&&pending.isEmpty()){
                        if(!cleanupBlocked&&savedForCleanup&&savedAudio.length()==savedBytes
                            &&new File(savedAudio.getParentFile(),id+".json").isFile()){
                            try{
                                begin("delete","Removing saved recording from recorder",10000);
                                ble.send(JwdProtocol.deleteFile(dir,name));publish();
                            }catch(Exception e){finishCleanup(false,true);}
                            return;
                        }
                        cleanupFailed=true;
                        advanceSync();
                    }else publish();
                });
            }catch(Exception e){
                if(completedTask==null)source.delete();
                handler.post(()->{
                    converting=false;releaseWake();
                    if(destroyed||!sessionCurrent()||!identity.equals(store.scope())||link!=linkGeneration)return;
                    if(completedTask!=null){
                        checkpoint=completedTask;
                        transferFailed(e.getMessage(),true);return;
                    }
                    syncFailed(e.getMessage());
                    if(ownership.changing()){ownershipInventory=false;ownershipReading=false;ownership.fail(e.getMessage());}
                    else problem("Audio could not finish syncing: "+e.getMessage()+". Original audio is kept.");
                });
            }
        });
    }
    private void finishCleanup(boolean removed,boolean unconfirmed){
        done("delete");
        cleanupFailed|=!removed;
        cleanupBlocked|=unconfirmed;
        log(removed?"Removed saved recording from recorder":CLEANUP_FAILED);
        advanceSync();
        publish();
    }
    private void advanceSync(){
        try{nextSyncFile();}catch(Exception e){syncFailed(e.getMessage());problem(e.getMessage());}
    }
    private void transferFailed(String reason){transferFailed(reason,false);}
    private void transferFailed(String reason,boolean fresh){
        if(checkpoint!=null && !ownership.changing()){
            String stage="recovering";
            try{checkpoint.retry(fresh);if(checkpoint.failures>=3)stage="waiting_retry";}
            catch(IOException failure){abortTransfer();syncFailed(failure.getMessage());problem(failure.getMessage());return;}
            abortTransfer();resetSync();ble.close();linkGeneration++;authorized=false;connected=false;recordState=-1;pending="";operation++;
            recoveryStage=stage;message=reason;wakeRecovery(2000);publish();return;
        }
        abortTransfer();syncFailed(reason);ble.close();authorized=false;connected=false;recordState=-1;pending="";operation++;if(ownership.changing()){ownershipInventory=false;ownershipReading=false;ownership.fail(reason);}else problem(reason);}
    private void abortTransfer(){
        handler.removeCallbacks(transferWatch);if(receiver!=null)try{receiver.close();}catch(Exception ignored){}receiver=null;
        if(raw!=null&&checkpoint==null)raw.delete();raw=null;checkpoint=null;if(!converting)releaseWake();
    }
    private void releaseWake(){if(wake!=null&&wake.isHeld())wake.release();}
    private void log(String s){logs.add(new SimpleDateFormat("HH:mm:ss",Locale.CHINA).format(new Date())+" "+s);while(logs.size()>60)logs.remove(0);}
    private void problem(String reason){message=reason==null?"Action failed. Try again.":reason;log(message);publish();}
    /** A device event anchors the clock; UI ticks must not depend on further BLE replies. */
    static long elapsed(JSONObject state,long now){
        long value=state.optLong("elapsed_ms");
        if(state.optInt("record_state",-1)==1&&state.optBoolean("connected")&&state.optBoolean("authorized")&&state.has("elapsed_at"))
            value+=Math.max(0,now-state.optLong("elapsed_at"));
        return Math.max(0,value);
    }
    private void publish(){
        if(destroyed)return;try{
            JSONObject s=new JSONObject().put("message",message).put("connection_stage",connectionStage).put("jwd_service_verified",gattVerified).put("system_pairing_requested",pairingRequested).put("system_pairing_variant",pairingVariant).put("system_pairing_stage",pairingStage).put("scanning",scanning).put("compatibility_scan",compatibilityScanning).put("connected",connected).put("authorized",authorized).put("name",deviceName).put("address",address).put("battery",battery).put("firmware",firmware).put("capacity",capacity).put("record_state",recordState).put("record_name",recordName).put("record_start",recordStart).put("directory",directory).put("pending",pending).put("converting",converting).put("last_draft",lastDraft).put("busy",converting||receiver!=null||!pending.isEmpty()).put("receiving",receiver!=null||pending.equals("download")).put("received",receiver==null?0:receiver.received()).put("expected",receiver==null?0:receiver.expected).put("devices",verifiedDevices()).put("dirs",new JSONArray(dirs)).put("files",new JSONArray(files)).put("log",new JSONArray(logs));
            s.put("ownership",ownership.view()).put("syncing",syncing||syncScheduled).put("sync_target",syncTarget).put("sync_error",syncError).put("cleanup_failed",cleanupFailed).put("busy",syncing||syncScheduled||converting||receiver!=null||!pending.isEmpty()||ownership.changing()&&compatibilityToken.isEmpty());
            JSONArray rows=new JSONArray();
            for(JSONObject file:files)rows.put(new JSONObject(file.toString()));
            RecorderSyncTask visible=checkpoint;
            for(RecorderSyncTask item:transferTasks.values()){
                if(!item.device.equals(address)||!item.root.equals(store.folder()))continue;
                if(visible==null)visible=item;
                JSONObject row=null;
                for(int n=0;n<rows.length();n++){
                    JSONObject f=rows.getJSONObject(n);
                    if(item.name.equals(f.optString("name"))&&item.directory.equals(f.optString("dir",directory))){row=f;break;}
                }
                if(row==null){row=new JSONObject().put("name",item.name).put("dir",item.directory);rows.put(row);}
                row.put("sync_task",true).put("sync_active",item==checkpoint).put("sync_waiting",item.retryAt>System.currentTimeMillis());
            }
            s.put("files",rows).put("recovery_stage",recoveryStage);
            if(receiver==null&&visible!=null){s.put("received",visible.part().length()).put("expected",visible.total);}
            long now=SystemClock.elapsedRealtime();
            long elapsed=recordState>0?Math.max(0,(recordState==2?recordPausedAt:now)-recordStart-recordPausedTotal)
                :recordName.isEmpty()?0:elapsed(new JSONObject(snapshot),now);
            s.put("elapsed_ms",elapsed).put("elapsed_at",now);
            s.put("silent_discovery",silentDiscovery).put("connection_epoch",connectionEpoch).put("owner_scope",connectionOwner);
            snapshot=s.toString();if(foreground&&now-lastPublish>500){((NotificationManager)getSystemService(NOTIFICATION_SERVICE)).notify(13,notification(silentDiscovery?"Recorder service":message));}lastPublish=now;
        }catch(Exception ignored){}
    }
    private JSONArray verifiedDevices(){
        return new JSONArray(found.values());
    }
    @Override public void onDestroy(){
        try{unregisterReceiver(pairingReceiver);}catch(IllegalArgumentException ignored){}
        active=false;handler.post(()->{
            if(syncing||syncScheduled||receiver!=null||converting){syncFailed("Recorder sync interrupted");converting=false;}
            releaseRecordingWake();stopScan();abortTransfer();ble.close();connected=false;authorized=false;recordState=-1;pending="";operation++;
            publish();destroyed=true;releaseWake();thread.quitSafely();
        });
        handler.removeCallbacks(recoveryWake);ownership.dispose();decoder.shutdownNow();super.onDestroy();
    }
}
