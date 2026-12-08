import Foundation
import SwiftData
import CoreData

/// Denemeler ve çalışma kayıtları. iCloud hesabı varsa kullanıcının kendi iCloud'undaki özel alana yedeklenir
/// (CloudKit özel veritabanı: yalnızca kullanıcı erişir, biz göremeyiz). Yoksa yalnızca telefonda kalır.
/// CloudKit'teki karşılığı tools/cloudkit-schema.ckdb'de; model değişirse o da değişmeli.
enum Persistence {
    static let cloudContainer = "iCloud.com.denizgoksu.netmetre"

    /// Açılışta iCloud eşitlemesi kurulabildi mi. Ayarlar'daki yedekleme bilgisi buna bakar.
    private(set) static var syncsWithICloud = false
    /// Veritabanı dosyası hiç açılamadı: uygulama çökmesin diye geçici bellekte çalışıyor, Ayarlar uyarır.
    private(set) static var storeUnavailable = false

    /// Son başarılı iCloud eşitlemesi ve son hata; Ayarlar'daki yedekleme kartında görünür.
    @MainActor static let monitor = SyncMonitor()

    static func makeContainer() -> ModelContainer {
        let schema = Schema([Deneme.self, Calisma.self])
        #if DEBUG
        // Örnek veriler kişinin iCloud'una gitmesin; ekran görüntüsü ve deneme için yerel depo.
        let localOnly = UserDefaults.standard.bool(forKey: "ornekVeri") || UserDefaults.standard.bool(forKey: "yerel")
        if UserDefaults.standard.bool(forKey: "icloudSema") { uploadSchemaToDevelopment() }
        #else
        let localOnly = false
        #endif
        if !localOnly,
           let container = try? ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, cloudKitDatabase: .private(cloudContainer))) {
            syncsWithICloud = true
            return container
        }
        if let container = try? ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, cloudKitDatabase: .none)) {
            return container
        }
        // Dosya açılamıyorsa (bozulma, uyumsuz model) her açılışta çökmek yerine geçici bellekte çalış.
        // Dosya silinmez; bir sonraki sürüm onu yeniden açmayı dener.
        NSLog("Netmetre: veritabanı açılamadı, geçici bellek kullanılıyor")
        storeUnavailable = true
        return try! ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true))
    }

    #if DEBUG
    /// -icloudSema YES: veri yapısını iCloud'un geliştirme ortamına yükler (simülatörde iCloud hesabı gerekir).
    /// Hesapsız yol: tools/cloudkit-schema.ckdb ve cktool.
    private static func uploadSchemaToDevelopment() {
        guard let model = NSManagedObjectModel.makeManagedObjectModel(for: [Deneme.self, Calisma.self]) else { return }
        let description = NSPersistentStoreDescription(url: URL.temporaryDirectory.appending(path: "sema.store"))
        description.cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(containerIdentifier: cloudContainer)
        description.shouldAddStoreAsynchronously = false
        let container = NSPersistentCloudKitContainer(name: "NetmetreSema", managedObjectModel: model)
        container.persistentStoreDescriptions = [description]
        container.loadPersistentStores { _, error in
            if let error { NSLog("NETMETRE-SEMA depo açılamadı: %@", String(describing: error)) }
        }
        do {
            try container.initializeCloudKitSchema()
            NSLog("NETMETRE-SEMA tamam")
        } catch {
            NSLog("NETMETRE-SEMA hata: %@", String(describing: error))
        }
        for store in container.persistentStoreCoordinator.persistentStores {
            try? container.persistentStoreCoordinator.remove(store)
        }
    }
    #endif
}

/// iCloud eşitleme olaylarını dinler (NSPersistentCloudKitContainer, SwiftData'nın altında da çalışır).
@Observable @MainActor
final class SyncMonitor {
    private(set) var lastSuccess: Date?
    private(set) var lastError: String?

    init() {
        NotificationCenter.default.addObserver(forName: NSPersistentCloudKitContainer.eventChangedNotification,
                                               object: nil, queue: .main) { [weak self] note in
            guard let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event, let end = event.endDate else { return }
            let succeeded = event.succeeded, isSetup = event.type == .setup
            let error = event.error as NSError?
            MainActor.assumeIsolated {
                if succeeded {
                    if !isSetup { self?.lastSuccess = end }
                    self?.lastError = nil
                } else if let error {
                    // Hesap yokken gelen kurulum hatası Ayarlar'da zaten "sadece bu telefonda" olarak görünür.
                    guard error.code != 134400 else { return }
                    self?.lastError = error.localizedFailureReason ?? error.localizedDescription
                }
            }
        }
    }
}
