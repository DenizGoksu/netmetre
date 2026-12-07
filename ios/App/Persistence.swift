import Foundation
import SwiftData
import CoreData

/// Denemeler ve çalışma kayıtları. iCloud hesabı varsa kullanıcının kendi iCloud'undaki özel alana yedeklenir
/// (CloudKit özel veritabanı: yalnızca kullanıcı erişir, biz göremeyiz). Yoksa yalnızca telefonda kalır.
enum Persistence {
    static let cloudContainer = "iCloud.com.denizgoksu.netmetre"

    /// Açılışta iCloud eşitlemesi kurulabildi mi. Ayarlar'daki yedekleme bilgisi buna bakar.
    private(set) static var syncsWithICloud = false

    static func makeContainer() -> ModelContainer {
        let schema = Schema([Deneme.self, Calisma.self])
        #if DEBUG
        // Örnek veriler kişinin iCloud'una gitmesin; ekran görüntüsü ve deneme için yerel depo.
        let localOnly = UserDefaults.standard.bool(forKey: "ornekVeri") || UserDefaults.standard.bool(forKey: "yerel")
        if UserDefaults.standard.bool(forKey: "icloudSema") { uploadSchemaToDevelopment(schema) }
        #elseif CLOUDKIT_SCHEMA
        // Şema derlemesi (tools/testflight.sh --sema): iCloud geliştirme ortamına bağlanır, açılışta şemayı bir kez yükler.
        let localOnly = false
        if !UserDefaults.standard.bool(forKey: "semaYuklendi") {
            uploadSchemaToDevelopment(schema)
            UserDefaults.standard.set(true, forKey: "semaYuklendi")
        }
        #else
        let localOnly = false
        #endif
        if !localOnly,
           let container = try? ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, cloudKitDatabase: .private(cloudContainer))) {
            syncsWithICloud = true
            return container
        }
        return try! ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, cloudKitDatabase: .none))
    }

    #if DEBUG || CLOUDKIT_SCHEMA
    /// -icloudSema YES: veri yapısını iCloud'un geliştirme ortamına yükler (iCloud hesabı açık olmalı).
    /// TestFlight ve App Store canlı ortamı kullanır; şema oraya CloudKit Console'dan "Deploy Schema Changes" ile aktarılır.
    private static func uploadSchemaToDevelopment(_ schema: Schema) {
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
            NSLog("NETMETRE-SEMA tamam: şema iCloud geliştirme ortamına yüklendi")
        } catch {
            NSLog("NETMETRE-SEMA hata: %@", String(describing: error))
        }
        for store in container.persistentStoreCoordinator.persistentStores {
            try? container.persistentStoreCoordinator.remove(store)
        }
    }
    #else
    private static func uploadSchemaToDevelopment(_ schema: Schema) {}
    #endif
}
