package com.teno.app;

import java.io.*;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.util.Properties;

/** Persistent checkpoint for one file in the current account's private draft directory. */
final class RecorderSyncTask {
    final File root, meta;
    final String device, directory, name, folder;
    final long duration;
    long total, highWater, retryAt;
    int failures;
    boolean fullRead;

    static RecorderSyncTask open(File root, String device, String directory, String name, long seconds, String folder) throws IOException {
        String key = java.util.UUID.nameUUIDFromBytes((device+"\n"+directory+"\n"+name+"\n"+seconds)
                .getBytes(java.nio.charset.StandardCharsets.UTF_8)).toString();
        File meta = new File(root,"recorder-"+key+".sync");
        Properties p = new Properties();
        if (meta.isFile()) {
            try (InputStream in = new FileInputStream(meta)) { p.load(in); }
            if (!device.equals(p.getProperty("device")) || !directory.equals(p.getProperty("directory"))
                    || !name.equals(p.getProperty("name")) || !Long.toString(seconds).equals(p.getProperty("duration")))
                throw new IOException("Recorder task identity changed");
        }
        RecorderSyncTask task = new RecorderSyncTask(root,meta,device,directory,name,seconds,p.getProperty("folder",folder));
        task.total = Long.parseLong(p.getProperty("total","0"));
        task.highWater = Long.parseLong(p.getProperty("highWater","0"));
        task.failures = Integer.parseInt(p.getProperty("failures","0"));
        task.retryAt = Long.parseLong(p.getProperty("retryAt","0"));
        task.fullRead = Boolean.parseBoolean(p.getProperty("fullRead","false"));
        if (!meta.isFile()) task.save();
        return task;
    }
    private RecorderSyncTask(File root, File meta, String device, String directory, String name, long duration, String folder) {
        this.root=root; this.meta=meta; this.device=device; this.directory=directory; this.name=name; this.duration=duration; this.folder=folder;
    }
    private File part(boolean replacement) { return new File(root,meta.getName()+(replacement?".replacement":".part")); }
    File part() { return part(fullRead); }
    long offset() { return fullRead ? 0 : Math.max(0,Math.min(total,part().length())-4096); }
    void save() throws IOException {
        Properties p = new Properties();
        p.setProperty("device",device); p.setProperty("directory",directory); p.setProperty("name",name);
        p.setProperty("duration",Long.toString(duration)); p.setProperty("folder",folder); p.setProperty("total",Long.toString(total));
        p.setProperty("highWater",Long.toString(highWater)); p.setProperty("failures",Integer.toString(failures));
        p.setProperty("retryAt",Long.toString(retryAt)); p.setProperty("fullRead",Boolean.toString(fullRead));
        File tmp = new File(root,meta.getName()+".new");
        try (FileOutputStream out=new FileOutputStream(tmp)) { p.store(out,null); out.getFD().sync(); }
        Files.move(tmp.toPath(),meta.toPath(),StandardCopyOption.ATOMIC_MOVE,StandardCopyOption.REPLACE_EXISTING);
    }
    void retry(boolean fresh) throws IOException {
        long bytes=part().length();
        failures=bytes>highWater ? 1 : Math.min(failures+1,3);
        highWater=Math.max(highWater,bytes); fullRead |= fresh;
        retryAt=System.currentTimeMillis()+(failures>=3?120000:failures==2?5000:1000);
        save();
    }
    static java.util.List<RecorderSyncTask> pending(File root,String device) {
        java.util.List<RecorderSyncTask> tasks=new java.util.ArrayList<>();
        File[] files=root.listFiles((dir,name)->name.startsWith("recorder-")&&name.endsWith(".sync"));
        if(files==null)return tasks;
        for(File f:files){
            Properties p=new Properties();
            try(InputStream in=new FileInputStream(f)){
                p.load(in);
                if(device.equals(p.getProperty("device"))){
                    RecorderSyncTask task=open(root,device,p.getProperty("directory"),p.getProperty("name"),Long.parseLong(p.getProperty("duration")),p.getProperty("folder",""));
                    if(task.meta.equals(f))tasks.add(task);
                }
            }catch(IOException|IllegalArgumentException ignored){/* Keep an unreadable checkpoint for the next inventory. */}
        }
        return tasks;
    }
    void remove() { part(false).delete(); part(true).delete(); meta.delete(); }
}
