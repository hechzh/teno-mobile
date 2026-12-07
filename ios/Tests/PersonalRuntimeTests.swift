import XCTest
@testable import Teno

private final class FixtureProtocol: URLProtocol {
    static var respond: ((URLRequest) throws -> (Int,JSONObject))?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let (code,value) = try Self.respond!(request)
            client?.urlProtocol(self,didReceive:HTTPURLResponse(url:request.url!,statusCode:code,httpVersion:nil,headerFields:["Content-Type":"application/json"])!,cacheStoragePolicy:.notAllowed)
            client?.urlProtocol(self,didLoad:try jsonData(value)); client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self,didFailWithError:error) }
    }
    override func stopLoading() {}
}

final class PersonalRuntimeTests: XCTestCase {
    @MainActor func testCardStopsRetryOnOneLinkThenSkipOnlyTheFailedFile() async throws {
        let (store,api) = try fixture()
        store.identity("first","fixture")
        try store.saveTokens(["access_token":"fixture"])
        store.rememberRecorder("fixture-card","Fixture")
        FixtureProtocol.respond = { request in
            XCTAssertTrue(request.url!.path.hasSuffix("/recorders/connection-key"))
            return (200,["device_key":String(repeating:"A",count:16)])
        }
        let card = JwdCardFixture(), root = try store.directory()
        let cleaned = expectation(description:"Only the verified recording is removed")
        let rescanned = expectation(description:"Automatic scan remembers the skipped recording")
        var badReads = 0, goodReads = 0, deletes = [String](), saved = [String]()
        var commands = [String]()
        var scanningAgain = false
        let audio = PCMFile.header(32000) + Data(repeating:0,count:32000)
        card.onCommand = { command in
            let parts = command.components(separatedBy:"&")
            commands.append(parts[1])
            switch parts[1] {
            case "SK": card.reply("MCU&SK&OK")
            case "STE": card.reply("MCU&STE&0")
            case "LIST_DIRS":
                card.reply("MCU&DIRS&REC"); card.reply("MCU&DIRS_SUM&1")
            case "LIST":
                card.reply("MCU&F&REC&bad&1")
                if deletes.isEmpty { card.reply("MCU&F&REC&good&1") }
                card.reply(deletes.isEmpty ? "MCU&LIST&2" : "MCU&LIST&1")
                if scanningAgain { rescanned.fulfill() }
            case "U", "C":
                if parts[3] == "bad" {
                    badReads += 1
                    switch badReads {
                    case 1: card.reply("MCU&U&ERR")
                    case 2:
                        card.reply("MCU&U&10000")
                        card.audio(Data(repeating:7,count:6000))
                        card.reply("MCU&SHUT")
                    case 3:
                        XCTAssertEqual(command,"APP&C&REC&bad&1904")
                        card.reply("MCU&U&ERR")
                    default: XCTFail("A skipped recording was requested again")
                    }
                    // Duplicate terminal events and late headers/bytes cannot start the next attempt.
                    card.reply("MCU&SHUT"); card.reply("MCU&U&10000")
                    card.audio(Data(repeating:255,count:64)); card.reply("MCU&OFF&FFFFFFFF")
                } else {
                    XCTAssertEqual(parts[3],"good")
                    goodReads += 1
                    if goodReads == 1 { card.reply("MCU&SHUT"); return }
                    card.reply("MCU&U&" + String(audio.count)); card.audio(audio); card.reply("MCU&OFF")
                }
            case "D":
                deletes.append(parts[3])
                XCTAssertEqual(parts[3],"good")
                card.reply("MCU&D&OK"); cleaned.fulfill()
            default: break
            }
        }
        defer { card.onCommand = nil; FixtureProtocol.respond = nil }
        func connect() throws -> JwdRecorder {
            let recorder = JwdRecorder(store:store,api:api,sdk:card.client,linkIsConnected:{ _ in true },saved:{ saved.append($0) })
            try recorder.ownership.connectWithKey(id:store.recorderId,name:"Fixture")
            return recorder
        }
        let first = try connect()
        await fulfillment(of:[cleaned],timeout:35)
        XCTAssertFalse(first.busy)
        XCTAssertEqual(badReads,3,"\(first.status), commands \(commands)"); XCTAssertEqual(goodReads,2)
        XCTAssertEqual(deletes,["good"]); XCTAssertEqual(saved.count,1)
        let skipped = try XCTUnwrap(RecorderSyncTask.pending(root,device:"fixture-card").first)
        XCTAssertEqual(skipped.name,"bad"); XCTAssertTrue(skipped.skipped)
        XCTAssertEqual(skipped.cardFailure?.attempts,3); XCTAssertEqual(skipped.cardFailure?.reply,"MCU&U&ERR")
        XCTAssertEqual(skipped.stored(root),6000)
        XCTAssertEqual(try Data(contentsOf:skipped.part(root)),Data(repeating:7,count:6000))
        let copied = try store.draft(try XCTUnwrap(saved.first),owner:store.scope)
        XCTAssertEqual(try Data(contentsOf:URL(fileURLWithPath:string(copied["path"]))),audio)
        let entry: JSONObject = ["dir":"REC","name":"bad","duration":1]
        XCTAssertFalse(store.hasRecorderSync("fixture-card",entry,owner:store.scope))
        XCTAssertFalse(try RecorderSyncTask.open(root,device:"other-card",entry:entry,folder:"").skipped)
        scanningAgain = true
        let second = try connect()
        await fulfillment(of:[rescanned],timeout:15)
        XCTAssertFalse(second.busy)
        XCTAssertEqual(badReads,3); XCTAssertEqual(goodReads,2); XCTAssertEqual(deletes,["good"])
    }

    @MainActor func testFilenameHistoryAndWrongCardCRCOnlyCleanTheNewPlayableCopy() async throws {
        let (store,api) = try fixture()
        store.identity("first","fixture")
        try store.saveTokens(["access_token":"fixture"])
        store.rememberRecorder("fixture-card","Fixture")
        store.recordRecorderSync("fixture-card",["dir":"OLD","name":"archived","duration":9],id:"older-save",owner:store.scope)
        FixtureProtocol.respond = { request in
            XCTAssertTrue(request.url!.path.hasSuffix("/recorders/connection-key"))
            return (200,["device_key":String(repeating:"A",count:16)])
        }
        let card = JwdCardFixture()
        let cleaned = expectation(description:"Only the newly saved source is cleaned")
        let audio = PCMFile.header(32000) + Data(repeating:0,count:32000)
        var scans = 0, reads = [String](), deletes = [String](), saved = [String]()
        let recorder = JwdRecorder(store:store,api:api,sdk:card.client,linkIsConnected:{ _ in true },saved:{ saved.append($0) })
        defer { recorder.cancelAccountConnection(); card.onCommand = nil; FixtureProtocol.respond = nil }
        card.onCommand = { command in
            let fields = command.components(separatedBy:"&")
            switch fields[1] {
            case "SK": card.reply("MCU&SK&OK")
            case "STE": card.reply("MCU&STE&0")
            case "LIST_DIRS":
                scans += 1
                card.reply("MCU&DIRS&ONE"); card.reply("MCU&DIRS&TWO"); card.reply("MCU&DIRS_SUM&2")
            case "LIST":
                if fields[2] == "ONE" {
                    card.reply("MCU&F&ONE&archived&14"); card.reply("MCU&F&ONE&unplayable&1")
                    card.reply("MCU&F&ONE&fresh&1"); card.reply("MCU&LIST&3")
                } else {
                    card.reply("MCU&F&TWO&fresh&7"); card.reply("MCU&LIST&1")
                }
            case "U","C":
                reads.append(fields[2] + "/" + fields[3])
                if fields[3] == "unplayable" {
                    card.reply("MCU&U&1"); card.audio(Data([7])); card.reply("MCU&OFF")
                    return
                }
                guard fields[2] == "ONE", fields[3] == "fresh" else { XCTFail("Unexpected read: " + command); return }
                card.reply("MCU&U&" + String(audio.count))
                card.audio(Data(audio.prefix(4096)))
                card.reply("MCU&OFF&FFFFFFFF"); card.reply("MCU&OFF&00000000")
                XCTAssertTrue(saved.isEmpty); XCTAssertTrue(deletes.isEmpty)
                card.audio(Data(audio.dropFirst(4096)))
            case "D":
                deletes.append(fields[2] + "/" + fields[3])
                XCTAssertEqual(saved.count,1)
                card.reply("MCU&D&OK"); cleaned.fulfill()
            default: break
            }
        }
        try recorder.ownership.connectWithKey(id:store.recorderId,name:"Fixture")
        await fulfillment(of:[cleaned],timeout:35)
        XCTAssertEqual(scans,1)
        XCTAssertEqual(reads,["ONE/unplayable","ONE/fresh"])
        XCTAssertEqual(deletes,["ONE/fresh"])
        let draft = try store.draft(try XCTUnwrap(saved.first))
        XCTAssertEqual(try Data(contentsOf:URL(fileURLWithPath:string(draft["path"]))),audio)
        XCTAssertEqual(string(draft["validation"]),"length + end marker + playable local copy")
        XCTAssertEqual(store.savedRecorderNames("fixture-card"),Set(["archived","fresh"]))
    }

    @MainActor func testFilenameHistoryUsesOriginalNamesFromThisAccountAndCard() throws {
        let (store,_) = try fixture()
        store.identity("first","first")
        store.preferences.set("old-receipt",forKey:"recorder.synced." + store.scope + "/card-A/old/history.opus/7")
        var old = try store.newDraft("Renamed meeting",ext:"wav")
        old["source"] = "jwd_ble"; old["jwd_device"] = "card-A"; old["jwd_file"] = "original.opus"
        old["duration_ms"] = 1000
        try store.save(old)
        var imported = try store.newDraft("Imported title",ext:"wav")
        imported["source"] = "import"; try store.save(imported)
        XCTAssertEqual(store.savedRecorderNames("card-A"),Set(["history.opus","original.opus"]))
        XCTAssertTrue(store.savedRecorderNames("card-B").isEmpty)
        store.identity("second","second")
        XCTAssertTrue(store.savedRecorderNames("card-A").isEmpty)
    }

    @MainActor func testRecorderCheckpointRestoresAndValidatesOverlap() throws {
        let (store,_) = try fixture()
        let root = try store.directory("first")
        let file: JSONObject = ["dir":"REC","name":"example","duration":1]
        var task = try RecorderSyncTask.open(root,device:"card",entry:file,folder:"initial")
        defer { task.remove(root) }
        task.total = 65536; try task.save(root)
        let bytes = Data((0..<65536).map { UInt8($0 % 251) })
        try bytes.prefix(12000).write(to:task.part(root))
        let restored = try RecorderSyncTask.open(root,device:"card",entry:file,folder:"different")
        XCTAssertEqual(restored.folder,"initial"); XCTAssertEqual(restored.stored(root),12000)
        XCTAssertTrue(RecorderSyncTask.pending(root,device:"other").isEmpty)
        let handle = try FileHandle(forUpdating:task.part(root))
        defer { try? handle.close() }
        var saved: Int64 = 12000, cursor = restored.offset(root)
        try handle.seek(toOffset:UInt64(cursor))
        XCTAssertThrowsError(try RecorderSyncTask.append(Data([255]),handle:handle,cursor:&cursor,saved:&saved,total:task.total))
        try handle.seek(toOffset:UInt64(cursor))
        try RecorderSyncTask.append(bytes.subdata(in:Int(cursor)..<bytes.count),handle:handle,cursor:&cursor,saved:&saved,total:task.total)
        XCTAssertEqual(try Data(contentsOf:task.part(root)),bytes)
    }

    @MainActor func testRecorderSyncReceiptMatchesAccountDeviceAndCompleteListEntry() throws {
        let (store,_) = try fixture()
        let entry: JSONObject = ["dir":"20261130","name":"20261130201728.opus","duration":5]
        XCTAssertFalse(store.hasRecorderSync("card-a",entry,owner:"first"))
        store.recordRecorderSync("card-a",entry,id:"saved-draft",owner:"first")
        XCTAssertTrue(store.hasRecorderSync("card-a",entry,owner:"first"))
        XCTAssertFalse(store.hasRecorderSync("card-a",entry,owner:"second"))
        XCTAssertFalse(store.hasRecorderSync("card-b",entry,owner:"first"))
        for (field, value) in [("dir","20261201"),("name","different.opus"),("duration",6)] as [(String,Any)] {
            var changed = entry
            changed[field] = value
            XCTAssertFalse(store.hasRecorderSync("card-a",changed,owner:"first"))
        }
    }
    @MainActor func testProcessingLanguageFreezeRestartAndNextFile() throws {
        let (store,_) = try fixture(); store.identity("processing-082","fixture")
        store.preferences.set("zh",forKey:"interface_locale")
        var draft = try store.newDraft("语言测试",ext:"txt"); store.freezeGeneration(&draft); try store.save(draft)
        XCTAssertEqual(string(draft["output_language"]),"zh-CN")
        store.preferences.set("en",forKey:"interface_locale"); store.freezeGeneration(&draft)
        XCTAssertEqual(string(draft["output_language"]),"zh-CN")
        var restored = try store.draft(string(draft["id"])); store.freezeGeneration(&restored)
        XCTAssertEqual(string(restored["output_language"]),"zh-CN")
        var next = try store.newDraft("Next",ext:"txt"); store.freezeGeneration(&next)
        XCTAssertEqual(string(next["output_language"]),"en-US")
        var override = try store.newDraft("Override",ext:"txt")
        try store.generationOptions(&override,from:["output_language":"zh-CN","output_language_origin":"override"]);store.freezeGeneration(&override)
        XCTAssertEqual(string(override["output_language"]),"zh-CN")
        var following = try store.newDraft("Following",ext:"txt");store.freezeGeneration(&following)
        XCTAssertEqual(string(following["output_language"]),"en-US")
    }
    @MainActor func testOldUnsubmittedDraftGetsLanguageOnceButRemoteJobDoesNot() throws {
        let (store,_) = try fixture(); store.identity("migration-082","fixture")
        store.preferences.set("zh",forKey:"interface_locale")
        let local = try store.newDraft("Local",ext:"txt");try store.save(local)
        var remote = try store.newDraft("Remote",ext:"txt"); remote["recording_id"] = "already-uploaded";try store.save(remote)
        let migrated = store.drafts();XCTAssertEqual(string(migrated.first { string($0["id"]) == string(local["id"]) }?["output_language"]),"zh-CN")
        XCTAssertNil(migrated.first { string($0["id"]) == string(remote["id"]) }?["output_language"])
        store.preferences.set("en",forKey:"interface_locale")
        XCTAssertEqual(string(store.drafts().first { string($0["id"]) == string(local["id"]) }?["output_language"]),"zh-CN")
    }
    @MainActor func testLoggedOutRecorderRejectsNativeCommandsBeforeBluetooth() async throws {
        let (store,api) = try fixture()
        let recorder = JwdRecorder(store:store,api:api,saved:{ _ in })
        for action in [DeviceAction.scan,.compatibilityScan,.probe,.connect] {
            do { try await recorder.command(action,id:"",name:""); XCTFail("Expected sign-in guard") }
            catch let error as RuntimeFailure { XCTAssertEqual(error.code,"SIGN_IN") }
        }
        do { try await recorder.bind(id:UUID().uuidString,name:"Fixture",key:"1234567890123456",createNew:false); XCTFail("Expected sign-in guard") }
        catch let error as RuntimeFailure { XCTAssertEqual(error.code,"SIGN_IN") }
        recorder.cancelAccountConnection(); recorder.onAuthSuccess()
        XCTAssertFalse(recorder.authorized); XCTAssertFalse(recorder.busy)
    }
    @MainActor private func fixture() throws -> (NativeStore,SessionTransport) {
        let name = "com.teno.test." + UUID().uuidString
        let preferences = UserDefaults(suiteName:name)!
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        let vault = KeyVault(service:name)
        addTeardownBlock { preferences.removePersistentDomain(forName:name); try? vault.set("session",nil); try? FileManager.default.removeItem(at:folder) }
        let store = try NativeStore(preferences:preferences,root:folder,vault:vault); store.base = "https://fixture.invalid"
        let configuration = URLSessionConfiguration.ephemeral; configuration.protocolClasses = [FixtureProtocol.self]
        return (store,SessionTransport(store,session:URLSession(configuration:configuration)))
    }
    @MainActor func testLogin401IsCredentialsAndDoesNotRetainTokens() async throws {
        let (store,api) = try fixture()
        let bodies: [JSONObject] = [["code":"INVALID_CREDENTIALS","message":"Invalid username or password."],[:]]
        for body in bodies {
            FixtureProtocol.respond = { _ in (401,body) }
            do { try await api.login(server:store.base,username:"fixture",password:" fixture "); XCTFail("Expected failure") }
            catch let error as RuntimeFailure { XCTAssertEqual(error.code,"INVALID_CREDENTIALS"); XCTAssertFalse(error.message.contains("expired")) }
            XCTAssertFalse(store.state().signedIn); XCTAssertEqual(try store.token("access_token"),"")
        }
    }
    @MainActor func testPostLoginSessionFailureKeepsItsMeaning() async throws {
        let (store,api) = try fixture()
        FixtureProtocol.respond = { request in
            request.url!.path.hasSuffix("/login") ? (200,["access_token":"fixture","refresh_token":"fixture-refresh"]) : (401,["code":"UNAUTHORIZED"])
        }
        do { try await api.login(server:store.base,username:"fixture",password:"fixture"); XCTFail("Expected expired session") }
        catch let error as RuntimeFailure { XCTAssertEqual(error.code,"UNAUTHORIZED"); XCTAssertNotEqual(error.code,"INVALID_CREDENTIALS") }
        XCTAssertFalse(store.state().signedIn)
    }
    @MainActor func testCloudDefaultsOnAndExplicitOffSurvivesAccountSwitch() throws {
        let (store,_) = try fixture()
        store.identity("first","one"); XCTAssertTrue(store.cloudUpload); XCTAssertFalse(store.optionsSet)
        store.configure(cloud:false,live:false)
        store.identity("second","two"); XCTAssertTrue(store.cloudUpload)
        store.identity("first","one"); XCTAssertFalse(store.cloudUpload)
    }
    @MainActor func testSuccessfulLoginDoesNotRewriteAccountLanguagePreferences() async throws {
        let (store,api) = try fixture(); var methods: [String] = []
        FixtureProtocol.respond = { request in
            methods.append(request.httpMethod! + " " + request.url!.path)
            if request.url!.path.hasSuffix("/login") { return (200,["access_token":"fixture","refresh_token":"fixture-refresh"]) }
            if request.httpMethod == "GET", request.url!.path == "/api/v1/me" {
                return (200,["id":"fixture-user","settings":["language":"auto","summary_language":"zh-CN","timezone":"Asia/Shanghai"]])
            }
            return (500,["code":"UNEXPECTED_REQUEST"])
        }
        try await api.login(server:store.base,username:"fixture",password:"fixture")
        XCTAssertTrue(store.state().signedIn)
        XCTAssertEqual(methods,["POST /api/v1/auth/login","GET /api/v1/me"])
    }
    @MainActor func testSecureDeviceCodeAndLastDevicePolicy() throws {
        let (store,_) = try fixture()
        store.identity("owner","one")
        let code = try JwdRecorder.newDeviceCode()
        XCTAssertNotNil(code.range(of:"^[A-Za-z0-9]{16}$",options:.regularExpression))
        let identifier = UUID().uuidString
        try store.saveDeviceKey(identifier,code); XCTAssertEqual(try store.deviceKey(identifier),code)
        let scope = store.scope
        try store.logout(); XCTAssertEqual(try store.deviceKey(identifier),"")
        store.identity("other","two"); XCTAssertEqual(try store.deviceKey(identifier),"")
        store.identity("owner","one"); XCTAssertEqual(try store.deviceKey(identifier),code)
        try store.vault.set("device." + scope + "." + identifier,nil)
        let devices: [JSONObject] = [["address":"weak","rssi":-80,"name_match":true],["address":"strong","rssi":-30,"jwd":true],["address":"fake","rssi":-10,"name_match":true,"gatt_status":"unsupported"],["address":"speaker","rssi":-8]]
        XCTAssertEqual(JwdRecorder.connectionOrder(devices,previous:""),["strong","weak"])
        XCTAssertEqual(JwdRecorder.connectionOrder(devices,previous:"weak"),["weak","strong"])
        XCTAssertEqual(JwdRecorder.connectionOrder(devices,previous:"missing"),["strong","weak"])
        for prefix in ["PKT","N10","HV0","HQ24"] { XCTAssertTrue(JwdRecorder.candidateName(prefix + "_1234")) }
        XCTAssertTrue(JwdRecorder.candidateName("HQ-10_P_909DBB57")); XCTAssertFalse(JwdRecorder.candidateName("AirPods"))
    }
    @MainActor func testSilentRecorderDiscoveryOnlySelectsUniqueOrRememberedTarget() {
        XCTAssertEqual(JwdRecorder.automaticTargets([],remembered:"",excluding:[]),[])
        XCTAssertEqual(JwdRecorder.automaticTargets(["one"],remembered:"",excluding:[]),["one"])
        XCTAssertEqual(JwdRecorder.automaticTargets(["one","two"],remembered:"",excluding:[]),[])
        XCTAssertEqual(JwdRecorder.automaticTargets(["one","two"],remembered:"two",excluding:[]),["two"])
        XCTAssertEqual(JwdRecorder.automaticTargets(["one"],remembered:"missing",excluding:[]),[])
        XCTAssertEqual(JwdRecorder.automaticTargets(["one"],remembered:"",excluding:["one"]),[])
        XCTAssertEqual(JwdRecorder.automaticTargets(["one","two"],remembered:"one",excluding:["one"]),[])
    }
    @MainActor func testUnpairedRecorderStaysExcludedUntilAddedAgainByItsOwner() throws {
        let (store,_) = try fixture()
        let id = UUID().uuidString
        store.identity("first","one")
        store.rememberRecorder(id,"VTR7860_P_D2A79E02")
        store.removeLocalRecorder()
        XCTAssertEqual(store.recorderId,""); XCTAssertTrue(store.removedRecorders.contains(id))
        store.identity("second","two"); XCTAssertFalse(store.removedRecorders.contains(id))
        store.identity("first","one"); XCTAssertTrue(store.removedRecorders.contains(id))
        store.rememberRecorder(id,"VTR7860_P_D2A79E02")
        XCTAssertFalse(store.removedRecorders.contains(id)); XCTAssertEqual(store.recorderName,"VTR7860_P_D2A79E02")
    }
    @MainActor func testDocumentsRemainFilesAndLocalDraftsStayAccountScoped() throws {
        let (store,_) = try fixture()
        XCTAssertEqual(NativeImportCoordinator.kind("pdf"),"file"); XCTAssertNil(NativeImportCoordinator.kind("exe"))
        XCTAssertTrue(UploadQueue.remote(["file_id":"file-fixture"])); XCTAssertFalse(UploadQueue.remote(["id":"local"]))
        store.identity("first","one"); let draft = try store.newDraft("Fixture",ext:"txt"); try store.save(draft)
        store.identity("second","two"); XCTAssertTrue(store.drafts().isEmpty); XCTAssertThrowsError(try store.save(draft))
        store.identity("first","one"); XCTAssertEqual(store.drafts().count,1)
    }
    @MainActor func testLegacyLivePreferenceCannotEnableRecordingTimeTranscription() throws {
        let (store,api) = try fixture()
        store.preferences.set(true,forKey:"live_default")
        XCTAssertFalse(store.livePreview); XCTAssertFalse(store.state().livePreview)
        store.configure(cloud:false,live:true)
        XCTAssertFalse(store.livePreview); XCTAssertFalse(store.cloudUpload)
        let recorder = JwdRecorder(store:store,api:api,saved:{ _ in XCTFail("A live packet must not become a saved recording") })
        let before = store.drafts().count
        recorder.onRecordStream(Data(repeating:0,count:3200))
        XCTAssertEqual(store.drafts().count,before)
    }
    @MainActor func testIdleRTReplyIsNotMistakenForAnActiveRecording() {
        XCTAssertTrue(JwdRecorder.isStoppedReply(3,fileName:"0",seconds:0))
        XCTAssertTrue(JwdRecorder.isStoppedReply(0,fileName:nil,seconds:0))
        XCTAssertFalse(JwdRecorder.isStoppedReply(3,fileName:"recording.opus",seconds:0))
        XCTAssertFalse(JwdRecorder.isStoppedReply(1,fileName:"recording.opus",seconds:0))
    }
    @MainActor func testProtocolIdentityAndCompleteFileHashAreIndependentOfNamesAndOrder() throws {
        XCTAssertEqual(try RecorderOwnership.canonical("a0:b1:c2:d3:e4:f5"),"A0B1C2D3E4F5")
        XCTAssertEqual(try RecorderOwnership.canonical("A0-B1-C2-D3-E4-F5"),"A0B1C2D3E4F5")
        XCTAssertThrowsError(try RecorderOwnership.canonical("VTR7860_P_8CBEDB9C"))
        XCTAssertThrowsError(try RecorderOwnership.canonical("000000000000"))
        let first = ["folder/a.wav|2|hashA","folder/b.wav|3|hashB"]
        XCTAssertEqual(RecorderOwnership.inventoryHash(first),RecorderOwnership.inventoryHash(Array(first.reversed())))
        XCTAssertNotEqual(RecorderOwnership.inventoryHash(first),RecorderOwnership.inventoryHash(["folder/a.wav|2|changed","folder/b.wav|3|hashB"]))
        let (store,api) = try fixture(); store.identity("owner","one")
        let upload = UploadQueue(store:store,api:api)
        XCTAssertEqual(upload.fields(["id":"local-file","upload_client_id":"jwd-verified-file"]).first?.1,"jwd-verified-file")
    }
    @MainActor func testSameAccountRecoveryUsesServerKeyOnlyAfterVerifiedIdentity() async throws {
        let (store,api) = try fixture(); store.identity("owner","one"); try store.saveTokens(["access_token":"fixture"])
        let recorder: JSONObject = ["id":"owned-card","hardware_id":"A0B1C2D3E4F5","name":"VTR7860_P_8CBEDB9C","epoch":3]
        var requests: [String] = []
        FixtureProtocol.respond = { request in
            requests.append(request.url!.path)
            if request.url!.path.hasSuffix("/resolve") { return (200,["state":"owned","recorder":recorder]) }
            if request.url!.path.hasSuffix("/restore") { return (200,recorder.merging(["device_key":"OriginalCode1234"]){_,new in new}) }
            return (500,[:])
        }
        let controller=RecorderOwnership(store:store,api:api),port=OwnershipFixturePort(); controller.port=port
        try controller.identity("a0:b1:c2:d3:e4:f5",id:"new-phone-peripheral",name:"Renamed recorder")
        for _ in 0..<200 { if !port.keys.isEmpty { break }; try await Task.sleep(nanoseconds:10_000_000) }
        XCTAssertEqual(port.keys,["OriginalCode1234"]); XCTAssertEqual(requests,["/api/v1/recorders/resolve","/api/v1/recorders/owned-card/restore"])
        XCTAssertEqual(try store.deviceKey("new-phone-peripheral"),"OriginalCode1234")
        XCTAssertFalse(port.ready); try controller.accepted(); XCTAssertTrue(port.ready)
        store.identity("other","two"); XCTAssertEqual(try store.deviceKey("new-phone-peripheral"),"")
    }
    @MainActor func testVerifiedServiceConnectsWithAccountKeyWithoutRequestingIdentity() async throws {
        let (store,api) = try fixture(); store.identity("owner","one"); try store.saveTokens(["access_token":"fixture"])
        let key = "TestAccountKey12"
        var calls: [String] = []
        FixtureProtocol.respond = { request in
            calls.append(request.url!.lastPathComponent)
            return (200,["device_key":key])
        }
        let controller = RecorderOwnership(store:store,api:api), port = OwnershipFixturePort()
        controller.port = port
        try controller.connectWithKey(id:"peripheral",name:"HQ")
        for _ in 0..<200 { if !port.keys.isEmpty { break }; try await Task.sleep(nanoseconds:10_000_000) }
        XCTAssertEqual(port.keys,[key]); XCTAssertFalse(port.ready); XCTAssertEqual(try store.deviceKey("peripheral"),"")
        try controller.accepted()
        XCTAssertTrue(port.ready); XCTAssertFalse(port.readIdentity); XCTAssertFalse(controller.blocked)
        XCTAssertEqual(controller.state,"authorized"); XCTAssertEqual(controller.hardware,"")
        XCTAssertTrue(store.recorderIdentity("peripheral").isEmpty)
        XCTAssertEqual(calls,["connection-key"]); XCTAssertEqual(try store.deviceKey("peripheral"),key)
    }
    @MainActor func testRejectedKeyOrAccountChangeCannotConnectOrReplaceSavedCode() async throws {
        let (store,api) = try fixture(); store.identity("owner","one"); try store.saveTokens(["access_token":"fixture"])
        let saved = "OriginalCode1234", attempted = "TestAccountKey12"
        try store.saveDeviceKey("radio",saved)
        FixtureProtocol.respond = { _ in (200,["device_key":attempted]) }
        let controller = RecorderOwnership(store:store,api:api), port = OwnershipFixturePort(); controller.port = port
        try controller.connectWithKey(id:"radio",name:"HQ",original:attempted)
        for _ in 0..<200 { if !port.keys.isEmpty { break }; try await Task.sleep(nanoseconds:10_000_000) }
        XCTAssertEqual(port.keys,[attempted]); try controller.rejected()
        XCTAssertFalse(port.ready); XCTAssertEqual(try store.deviceKey("radio"),saved)
        try controller.connectWithKey(id:"radio",name:"HQ")
        for _ in 0..<200 { if port.keys.count == 2 { break }; try await Task.sleep(nanoseconds:10_000_000) }
        store.identity("other","two")
        XCTAssertThrowsError(try controller.accepted()); XCTAssertFalse(port.ready)
        XCTAssertEqual(try store.deviceKey("radio"),"")
    }
    @MainActor func testPendingOperationPreventsDirectConnectionWithSavedKey() async throws {
        let (store,api) = try fixture(); store.identity("owner","one"); try store.saveTokens(["access_token":"fixture"])
        try store.saveDeviceKey("radio","OriginalCode1234",verifiedDirect:true)
        FixtureProtocol.respond = { _ in (409,["code":"RECORDER_OPERATION_PENDING","message":"Continue the pending recorder operation."]) }
        let controller = RecorderOwnership(store:store,api:api), port = OwnershipFixturePort(); controller.port = port
        try controller.connectWithKey(id:"radio",name:"HQ")
        for _ in 0..<200 { if controller.state == "recovery_required" { break }; try await Task.sleep(nanoseconds:10_000_000) }
        XCTAssertEqual(controller.state,"recovery_required"); XCTAssertTrue(port.keys.isEmpty); XCTAssertFalse(port.ready)
        XCTAssertFalse(store.permitsOfflineRecorder("radio"))
        FixtureProtocol.respond = { _ in throw URLError(.notConnectedToInternet) }
        try controller.connectWithKey(id:"radio",name:"HQ")
        for _ in 0..<200 { if !controller.requesting { break }; try await Task.sleep(nanoseconds:10_000_000) }
        XCTAssertTrue(port.keys.isEmpty); XCTAssertFalse(port.ready)
    }
    @MainActor func testUnownedAndForeignCardsNeverReceiveAnAutomaticNewCode() async throws {
        let (store,api) = try fixture(); store.identity("owner","one"); try store.saveTokens(["access_token":"fixture"])
        for result in ["claim_required","transfer_required"] {
            FixtureProtocol.respond = { _ in (200,["state":result]) }
            let controller=RecorderOwnership(store:store,api:api),port=OwnershipFixturePort();controller.port=port
            try controller.identity("A0B1C2D3E4F5",id:"candidate",name:"VTR7860_P_8CBEDB9C")
            for _ in 0..<200 { if controller.state==result { break }; try await Task.sleep(nanoseconds:10_000_000) }
            XCTAssertEqual(controller.state,result);XCTAssertTrue(port.keys.isEmpty);XCTAssertFalse(port.ready)
        }
    }
    @MainActor func testKnownCardRestoresItsOwnKeyAndConnectsWithoutMacReadback() async throws {
        let (store,api) = try fixture(); store.identity("owner","one"); try store.saveTokens(["access_token":"fixture"])
        let card: JSONObject = ["id":"owned","hardware_id":"AABBCCDDEE01"]
        try store.recorderIdentity("peripheral",card)
        var calls: [String] = []
        FixtureProtocol.respond = { request in
            let path = request.url!.lastPathComponent; calls.append(path)
            switch path {
            case "resolve": return (200,["state":"owned","recorder":card])
            case "restore": return (200,card.merging(["device_key":"OriginalCode1234"]){ _,v in v })
            default: return (500,[:])
            }
        }
        let controller = RecorderOwnership(store:store,api:api), port = OwnershipFixturePort()
        controller.port = port
        try controller.connectWithKey(id:"peripheral",name:"HQ")
        for _ in 0..<200 { if !port.keys.isEmpty { break }; try await Task.sleep(nanoseconds:10_000_000) }
        XCTAssertEqual(port.keys,["OriginalCode1234"]); try controller.accepted()
        XCTAssertFalse(port.readIdentity); XCTAssertEqual(controller.hardware,""); XCTAssertEqual(controller.state,"owned")
        XCTAssertTrue(port.ready); XCTAssertEqual(calls,["restore"])
    }
}

@MainActor private final class OwnershipFixturePort: RecorderOwnershipPort {
    var keys: [String] = [], ready=false, readIdentity=false
    func ownershipKey(_ key: String){keys.append(key)}
    func ownershipReconnect(){}
    func ownershipInventory(){}
    func ownershipUnbind(){}
    func ownershipReady(){ready=true}
    func ownershipChanged(){}
    func ownershipClose(_ message: String){}
    func ownershipSeek(){}
    func ownershipReadIdentity(){ readIdentity=true }
}
