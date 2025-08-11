import Foundation
import WidgetKit

// 为小组件压缩图片的函数
func compressImageForWidget(_ image: UIImage) -> UIImage {
    let maxSize = CGSize(width: 80, height: 80)
    let originalSize = image.size
    
    // 如果图片已经足够小，直接返回
    if originalSize.width <= maxSize.width && originalSize.height <= maxSize.height {
        return image
    }
    
    // 计算缩放比例
    let scaleX = maxSize.width / originalSize.width
    let scaleY = maxSize.height / originalSize.height
    let scale = min(scaleX, scaleY)
    
    // 计算新的尺寸
    let newSize = CGSize(width: originalSize.width * scale, height: originalSize.height * scale)
    
    // 创建压缩后的图片
    UIGraphicsBeginImageContextWithOptions(newSize, false, 0.0)
    image.draw(in: CGRect(origin: .zero, size: newSize))
    let compressedImage = UIGraphicsGetImageFromCurrentImageContext()
    UIGraphicsEndImageContext()
    
    return compressedImage ?? image
}
import UIKit

// 护理液数据模型
struct CareFluidItem: Identifiable, Codable {
    var id = UUID()
    let createdDate: Date
    let changeStartDate: Date // 更换进度开始时间
    let frequency: Int // 更换频率（天）
    var isProcessed: Bool = false // 是否已处理（不再使用）
    
    // 支持自定义 id 和 createdDate 的完整构造器
    init(id: UUID = UUID(), createdDate: Date = Date(), changeStartDate: Date = Date(), frequency: Int, isProcessed: Bool = false) {
        self.id = id
        self.createdDate = createdDate
        self.changeStartDate = changeStartDate
        self.frequency = frequency
        self.isProcessed = isProcessed
    }
    
    // 计算下次更换时间
    var nextChangeDate: Date {
        return Calendar.current.date(byAdding: .day, value: frequency, to: changeStartDate) ?? changeStartDate
    }
    
    // 是否需要更换
    var needsChange: Bool {
        return Date() >= nextChangeDate
    }
    
    // 更换进度（0-1）
    var changeProgress: Double {
        let totalTime = TimeInterval(frequency * 24 * 60 * 60)
        let elapsedTime = Date().timeIntervalSince(changeStartDate)
        return min(1.0, elapsedTime / totalTime)
    }
    
    init(frequency: Int, changeStartDate: Date = Date()) {
        self.createdDate = Date()
        self.changeStartDate = changeStartDate
        self.frequency = frequency
        self.isProcessed = false
    }
}

// 旧格式的 CareFluidItem，用于向后兼容
struct OldCareFluidItem: Codable {
    let id: UUID
    let createdDate: Date
    let startDate: Date
    let frequency: Int
    let shelfLife: Int
}

enum LensType: String, CaseIterable, Codable, Hashable {
    case daily = "日抛"
    case weekly = "周抛"
    case biweekly = "双周抛"
    case monthly = "月抛"
    case quarterly = "季抛"
    case halfYearly = "半年抛"
    case yearly = "年抛"
    
    // 自定义解码逻辑，处理可能的版本兼容性问题
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(String.self)
        
        // 尝试直接初始化
        if let type = LensType(rawValue: rawValue) {
            self = type
        } else {
            // 如果失败，尝试映射旧版本的值
            switch rawValue {
            case "双周抛":
                self = .biweekly
            case "日抛":
                self = .daily
            case "周抛":
                self = .weekly
            case "月抛":
                self = .monthly
            case "季抛":
                self = .quarterly
            case "半年抛":
                self = .halfYearly
            case "年抛":
                self = .yearly
            default:
                // 如果都不匹配，默认使用日抛
                print("Unknown lens type: \(rawValue), defaulting to daily")
                self = .daily
            }
        }
    }
    
    var defaultDays: Double {
        switch self {
        case .daily: return 0.33 // 8小时
        case .weekly: return 7
        case .biweekly: return 14
        case .monthly: return 30
        case .quarterly: return 90
        case .halfYearly: return 180
        case .yearly: return 365
        }
    }
    
    var days: Double {
        return TimeSettings.shared.getDays(for: self)
    }
    
    var seconds: Int {
        return Int(days * 24 * 60 * 60)
    }
    
    var displayName: String {
        return self.rawValue
    }
    
}

// 时间设置管理类
class TimeSettings: ObservableObject {
    static let shared = TimeSettings()
    
    @Published var customDays: [LensType: Double] = [:]
    
    private init() {
        loadSettings()
    }
    
    func getDays(for type: LensType) -> Double {
        return customDays[type] ?? type.defaultDays
    }
    
    func setDays(for type: LensType, days: Double) {
        customDays[type] = days
        saveSettings()
    }
    
    func resetToDefault(for type: LensType) {
        customDays.removeValue(forKey: type)
        saveSettings()
    }
    
    func resetAllToDefault() {
        customDays.removeAll()
        saveSettings()
    }
    
    private func saveSettings() {
        let encoder = JSONEncoder()
        if let encoded = try? encoder.encode(customDays) {
            UserDefaults.standard.set(encoded, forKey: "timeSettings")
        }
    }
    
    private func loadSettings() {
        if let data = UserDefaults.standard.data(forKey: "timeSettings"),
           let decoded = try? JSONDecoder().decode([LensType: Double].self, from: data) {
            customDays = decoded
        }
    }
}

struct LensItem: Identifiable, Codable {
    var id = UUID()
    let name: String
    let type: LensType
    let createdDate: Date
    var startDate: Date
    var expiryDate: Date
    var isInStock: Bool
    var isReplaced: Bool = false
    var imageData: Data? = nil
    var careFluidReminder: CareFluidItem? = nil // 关联的护理液提醒
    var stockCount: Int = 1 // 囤货数量，默认为1
    
    // 支持完整字段的初始化器，便于编辑时赋值
    init(id: UUID = UUID(), name: String, type: LensType, createdDate: Date, startDate: Date, expiryDate: Date, isInStock: Bool, isReplaced: Bool = false, imageData: Data? = nil, careFluidReminder: CareFluidItem? = nil, stockCount: Int = 1) {
        self.id = id
        self.name = name
        self.type = type
        self.createdDate = createdDate
        self.startDate = startDate
        self.expiryDate = expiryDate
        self.isInStock = isInStock
        self.isReplaced = isReplaced
        self.imageData = imageData
        self.careFluidReminder = careFluidReminder
        self.stockCount = stockCount
    }
    
    // 主要的初始化方法
    init(name: String, type: LensType, startDate: Date = Date(), isInStock: Bool = false, imageData: Data? = nil, careFluidReminder: CareFluidItem? = nil, stockCount: Int = 1) {
        self.name = name
        self.type = type
        self.createdDate = Date()
        self.startDate = startDate
        self.isInStock = isInStock
        self.imageData = imageData
        self.careFluidReminder = careFluidReminder
        self.stockCount = stockCount
        if isInStock {
            // 囤货状态，过期时间设为创建时间（不计算过期）
            self.expiryDate = createdDate
        } else {
            // 立即开始使用或自定义开始时间
            // 修复：直接使用 TimeInterval 计算，避免精度丢失
            let totalTimeInterval = type.days * 24 * 60 * 60
            self.expiryDate = startDate.addingTimeInterval(totalTimeInterval)
        }
    }
    
    // 向后兼容的初始化方法（保持原有API）
    init(name: String, type: LensType, startDate: Date = Date()) {
        self.init(name: name, type: type, startDate: startDate, isInStock: false)
    }
    
    // 开始使用美瞳的方法
    mutating func startUsing(at date: Date = Date()) {
        guard isInStock else { return }
        
        self.isInStock = false
        self.startDate = date
        
        // 修复：直接使用 TimeInterval 计算，避免精度丢失
        let totalTimeInterval = type.days * 24 * 60 * 60
        self.expiryDate = date.addingTimeInterval(totalTimeInterval)
    }
    
    // 使用进度（0-1）
    var usageProgress: Double {
        guard !isInStock else { return 0.0 }
        let totalTime = type.days * 24 * 60 * 60
        let elapsedTime = Date().timeIntervalSince(startDate)
        return min(1.0, elapsedTime / totalTime)
    }
    
    // 自定义Codable实现以支持向后兼容
    enum CodingKeys: String, CodingKey {
        case id, name, type, createdDate, startDate, expiryDate, isInStock, isReplaced, imageData, careFluidReminder
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        type = try container.decode(LensType.self, forKey: .type)
        
        // 向后兼容：如果没有createdDate，使用startDate
        if let createdDate = try container.decodeIfPresent(Date.self, forKey: .createdDate) {
            self.createdDate = createdDate
        } else {
            self.createdDate = try container.decode(Date.self, forKey: .startDate)
        }
        
        startDate = try container.decode(Date.self, forKey: .startDate)
        expiryDate = try container.decode(Date.self, forKey: .expiryDate)
        
        // 向后兼容：如果没有isInStock，默认为false
        isInStock = try container.decodeIfPresent(Bool.self, forKey: .isInStock) ?? false
        
        isReplaced = try container.decodeIfPresent(Bool.self, forKey: .isReplaced) ?? false
        imageData = try container.decodeIfPresent(Data.self, forKey: .imageData)
        careFluidReminder = try container.decodeIfPresent(CareFluidItem.self, forKey: .careFluidReminder)
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(type, forKey: .type)
        try container.encode(createdDate, forKey: .createdDate)
        try container.encode(startDate, forKey: .startDate)
        try container.encode(expiryDate, forKey: .expiryDate)
        try container.encode(isInStock, forKey: .isInStock)
        try container.encode(isReplaced, forKey: .isReplaced)
        try container.encodeIfPresent(imageData, forKey: .imageData)
        try container.encodeIfPresent(careFluidReminder, forKey: .careFluidReminder)
    }
    
    var isExpired: Bool {
        // 囤货不计时，不会过期
        if isInStock { return false }
        
        let now = Date()
        let timeDifference = expiryDate.timeIntervalSince(now)
        let expired = timeDifference <= 0
        
        return expired
    }
}

// 用于囤货分组的 key
struct StockKey: Hashable {
    let name: String
    let type: LensType
}

class LensManager: ObservableObject {
    static let shared = LensManager()
    
    @Published var lenses: [LensItem] = []
    @Published var careFluidItems: [CareFluidItem] = []
    
    init() {
        print("LensManager: Starting initialization...")
        loadLenses()
        loadCareFluidItems()
        updateAppBadge()
        
        // 监听小组件数据更新触发
        startWidgetDataSyncTimer()
        
        // 立即保存一次数据，确保小组件有最新数据
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            print("LensManager: Initial saveLenses() call")
            self.saveLenses()
        }
        
        print("LensManager: Initialized with \(lenses.count) lenses and \(careFluidItems.count) care fluid items")
        
        // 为所有活跃美瞳的护理液设置通知
        scheduleNotificationsForLensCareFluidReminders()
    }
    
    func addLens(_ lens: LensItem) {
        lenses.append(lens)
        saveLenses()
        
        // 只有非囤货状态的美瞳才需要设置通知
        if !lens.isInStock {
            NotificationManager.shared.scheduleNotification(for: lens)
            
            // 如果美瞳有关联的护理液提醒，也设置护理液通知
            if let careFluidReminder = lens.careFluidReminder {
                NotificationManager.shared.scheduleCareFluidNotification(for: careFluidReminder)
                print("MainApp: Scheduled care fluid notification for new lens: \(lens.name)")
            }
        }
        updateAppBadge()
    }
    
    func startUsing(_ lens: LensItem, startDate: Date = Date()) {
        if let index = lenses.firstIndex(where: { $0.id == lens.id }) {
            lenses[index].startUsing(at: startDate)
            saveLenses()
            
            // 设置美瞳通知
            NotificationManager.shared.scheduleNotification(for: lenses[index])
            
            // 如果美瞳有关联的护理液提醒，也设置护理液通知
            if let careFluidReminder = lenses[index].careFluidReminder {
                NotificationManager.shared.scheduleCareFluidNotification(for: careFluidReminder)
                print("MainApp: Scheduled care fluid notification for lens starting use: \(lens.name)")
            }
            
            updateAppBadge()
        }
    }
    
    func editLens(_ lens: LensItem) {
        // TODO: 添加编辑逻辑（例如弹出编辑界面）
        print("编辑美瞳：\(lens.name)")
    }

    func editCareFluid(_ careFluid: CareFluidItem) {
        // TODO: 添加编辑逻辑（例如弹出编辑界面）
        print("编辑护理液")
    }
    
    func deleteLens(_ lens: LensItem) {
        // 如果美瞳有关联的护理液提醒，也取消护理液通知
        if let careFluidReminder = lens.careFluidReminder {
            NotificationManager.shared.cancelCareFluidNotification(for: careFluidReminder)
            print("MainApp: Cancelled care fluid notification for deleted lens: \(lens.name)")
        }
        
        lenses.removeAll { $0.id == lens.id }
        saveLenses()
        NotificationManager.shared.cancelNotification(for: lens)
        updateAppBadge()
    }
    
    func markAsReplaced(_ lens: LensItem) {
        if let index = lenses.firstIndex(where: { $0.id == lens.id }) {
            print("MainApp: Marking lens '\(lens.name)' as replaced")
            lenses[index].isReplaced = true
            // 触发 Published 变更
            self.lenses = self.lenses
            
            // 如果美瞳有关联的护理液提醒，清除相关的护理液项目并取消通知
            if let careFluidReminder = lens.careFluidReminder {
                print("MainApp: Removing associated care fluid item for lens '\(lens.name)'")
                print("MainApp: Care fluid item ID to remove: \(careFluidReminder.id)")
                print("MainApp: Current care fluid items count before removal: \(careFluidItems.count)")
                
                // 取消护理液通知
                NotificationManager.shared.cancelCareFluidNotification(for: careFluidReminder)
                
                careFluidItems.removeAll { $0.id == careFluidReminder.id }
                print("MainApp: Current care fluid items count after removal: \(careFluidItems.count)")
                
                // 异步保存护理液数据，避免阻塞主线程
                DispatchQueue.global(qos: .utility).async {
                    self.saveCareFluidItems()
                }
            }
            
            // 立即通知界面刷新，用户能立刻看到变灰
            DispatchQueue.main.async {
                self.objectWillChange.send()
            }
            
            // 异步执行较重的持久化和小组件更新任务
            let lensToCancel = lens
            DispatchQueue.global(qos: .utility).async {
                self.saveLenses()
                NotificationManager.shared.cancelNotification(for: lensToCancel)
                DispatchQueue.main.async {
                    self.updateAppBadge()
                }
            }
            
            // 调试输出
            let activeLenses = lenses.filter { !$0.isInStock && !$0.isReplaced }
            print("MainApp: After marking as replaced, active lenses count: \(activeLenses.count)")
            print("MainApp: All care fluid items after marking as replaced:")
            for (index, careFluid) in careFluidItems.enumerated() {
                print("MainApp: Care fluid \(index): id=\(careFluid.id), needsChange=\(careFluid.needsChange), isProcessed=\(careFluid.isProcessed)")
            }
        }
    }
    
    // 恢复美瞳（从历史记录恢复到活跃状态）
    func restoreLens(_ lens: LensItem) {
        if let index = lenses.firstIndex(where: { $0.id == lens.id }) {
            print("MainApp: Restoring lens '\(lens.name)' from history")
            
            // 将美瞳标记为活跃状态
            lenses[index].isReplaced = false
            // 触发 Published 变更
            self.lenses = self.lenses
            
            // 重新设置开始时间和过期时间
            let now = Date()
            lenses[index].startDate = now
            let totalTimeInterval = lenses[index].type.days * 24 * 60 * 60
            lenses[index].expiryDate = now.addingTimeInterval(totalTimeInterval)
            
            // 如果有护理液提醒，重新设置护理液开始时间
            if var careFluidReminder = lenses[index].careFluidReminder {
                careFluidReminder.isProcessed = false
                // 创建新的护理液提醒，重置开始时间
                let newCareFluid = CareFluidItem(
                    frequency: careFluidReminder.frequency,
                    changeStartDate: now
                )
                lenses[index].careFluidReminder = newCareFluid
                
                // 设置护理液通知
                NotificationManager.shared.scheduleCareFluidNotification(for: newCareFluid)
                print("MainApp: Scheduled care fluid notification for restored lens: \(lens.name)")
            }
            
            // 立即刷新UI
            DispatchQueue.main.async {
                self.objectWillChange.send()
            }
            
            // 异步保存与通知，避免阻塞UI
            let restoredLens = lenses[index]
            DispatchQueue.global(qos: .utility).async {
                self.saveLenses()
                NotificationManager.shared.scheduleNotification(for: restoredLens)
                DispatchQueue.main.async {
                    self.updateAppBadge()
                }
            }
            
            print("MainApp: Successfully restored lens '\(lens.name)' to active state")
        }
    }
    
    // 编辑美瞳
    func updateLens(_ lens: LensItem) {
        if let idx = lenses.firstIndex(where: { $0.id == lens.id }) {
            lenses[idx] = lens
            // 触发 Published 变更
            self.lenses = self.lenses
            // 异步保存，避免阻塞刷新
            DispatchQueue.global(qos: .utility).async {
                self.saveLenses()
            }
            // 强制触发UI更新
            DispatchQueue.main.async {
                self.objectWillChange.send()
            }
        }
    }
    
    // 更新美瞳图片
    func updateLensImage(_ lens: LensItem, image: UIImage) {
        guard let idx = lenses.firstIndex(where: { $0.id == lens.id }) else { return }
        if let data = image.jpegData(compressionQuality: 0.9) {
            lenses[idx].imageData = data
            saveLenses()
        }
    }
    
    // 使用一个囤货
    func useOneFromStock(_ lens: LensItem) {
        // 找到所有相同名称和类型的囤货
        let sameStockLenses = lenses.filter { 
            $0.isInStock && $0.name == lens.name && $0.type == lens.type 
        }
        
        if let firstLens = sameStockLenses.first {
            // 删除第一个囤货
            deleteLens(firstLens)
            
            // 创建一个新的使用中的美瞳
            let newActiveLens = LensItem(
                name: firstLens.name,
                type: firstLens.type,
                startDate: Date(),
                isInStock: false,
                imageData: firstLens.imageData,
                careFluidReminder: firstLens.careFluidReminder
            )
            
            // 添加到美瞳列表
            addLens(newActiveLens)
        }
    }
    
    // 使用一个囤货并设置护理液提醒
    func useOneFromStockWithCareFluid(_ lens: LensItem, careFluid: CareFluidItem) {
        // 找到所有相同名称和类型的囤货
        let sameStockLenses = lenses.filter { 
            $0.isInStock && $0.name == lens.name && $0.type == lens.type 
        }
        
        if let firstLens = sameStockLenses.first {
            // 删除第一个囤货
            deleteLens(firstLens)
            
            // 创建一个新的使用中的美瞳，包含护理液提醒
            let newActiveLens = LensItem(
                name: firstLens.name,
                type: firstLens.type,
                startDate: Date(),
                isInStock: false,
                imageData: firstLens.imageData,
                careFluidReminder: careFluid
            )
            

            
            // 添加到美瞳列表
            addLens(newActiveLens)
        }
    }
    
    private func updateAppBadge() {
        let expiredLensCount = lenses.filter { $0.isExpired && !$0.isReplaced }.count
        
        // 计算独立护理液的过期数量
        let expiredCareFluidCount = careFluidItems.filter { $0.needsChange && !$0.isProcessed }.count
        
        // 计算美瞳关联护理液的过期数量
        let activeLenses = lenses.filter { !$0.isInStock && !$0.isReplaced }
        let lensCareFluids = activeLenses.compactMap { $0.careFluidReminder }
        let expiredLensCareFluids = lensCareFluids.filter { $0.needsChange && !$0.isProcessed }.count
        
        let totalExpiredCount = expiredLensCount + expiredCareFluidCount + expiredLensCareFluids
        
        // 调试信息
        print("LensManager.updateAppBadge: 过期美瞳数量=\(expiredLensCount), 独立护理液过期数量=\(expiredCareFluidCount), 美瞳关联护理液过期数量=\(expiredLensCareFluids), 总数=\(totalExpiredCount)")
        
        NotificationManager.shared.updateAppBadge(expiredCount: totalExpiredCount)
        
        // 强制刷新界面
        DispatchQueue.main.async {
            self.objectWillChange.send()
        }
    }
    
    // 监听小组件数据更新触发
    private func startWidgetDataSyncTimer() {
        print("LensManager: Starting widget data sync timer")
        Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            self.checkWidgetDataUpdateTrigger()
        }
    }
    
    private func checkWidgetDataUpdateTrigger() {
        let userDefaults = UserDefaults(suiteName: "group.com.twinplanaet.Lens")
        if let triggerDate = userDefaults?.object(forKey: "widgetDataUpdateTrigger") as? Date {
            // 清除触发信号
            userDefaults?.removeObject(forKey: "widgetDataUpdateTrigger")
            userDefaults?.synchronize()
            
            // 先同步小组件数据变化
            print("LensManager: Detected widget data update trigger, syncing widget data")
            syncWithWidgetData()
            
            // 然后重新生成小组件数据
            print("LensManager: Regenerating widget data")
            saveLenses()
        } else {
            // 添加调试日志，确认监听器在工作
            print("LensManager: Checking widget data update trigger - no trigger found")
        }
    }
    
    private func saveLenses() {
        let userDefaults = UserDefaults(suiteName: "group.com.twinplanaet.Lens")
        
        // 保存完整数据到主应用存储
        if let encoded = try? JSONEncoder().encode(lenses) {
            userDefaults?.set(encoded, forKey: "mainAppLenses")
            userDefaults?.synchronize()
            print("MainApp: Saved \(lenses.count) lenses to main app storage")
        }
        
        // 为Widget创建轻量级数据（只保存最紧急的美瞳）
        let activeLenses = lenses.filter { !$0.isInStock && !$0.isReplaced }
        print("MainApp: Found \(activeLenses.count) active lenses for widget calculation")
        
        // 打印所有活跃美瞳的状态
        for (index, lens) in activeLenses.enumerated() {
            let isExpired = lens.isExpired
            let careFluidNeedsChange = lens.careFluidReminder?.needsChange ?? false
            let daysUntilExpiry = Calendar.current.dateComponents([.day], from: Date(), to: lens.expiryDate).day ?? 0
            let careFluidDaysSinceChange = lens.careFluidReminder.map { Calendar.current.dateComponents([.day], from: $0.changeStartDate, to: Date()).day ?? 0 } ?? 0
            let careFluidFrequency = lens.careFluidReminder?.frequency ?? 0
            
            print("MainApp: Lens \(index) '\(lens.name)' - expired: \(isExpired), careFluidNeedsChange: \(careFluidNeedsChange), daysUntilExpiry: \(daysUntilExpiry), careFluidDaysSinceChange: \(careFluidDaysSinceChange)/\(careFluidFrequency)")
        }
        
        guard !activeLenses.isEmpty else {
            print("MainApp: No active lenses found for widget")
            // 清除小组件数据，因为没有活跃美瞳
            userDefaults?.removeObject(forKey: "lenses")
            userDefaults?.synchronize()
            print("MainApp: Cleared widget data - no active lenses")
            // 通知小组件更新
            WidgetCenter.shared.reloadAllTimelines()
            print("MainApp: Notified widget to reload timelines after clearing data")
            return
        }
        
        // 找到最紧急的美瞳 - 优先级：过期/需要更换 > 剩余时间
        let mostUrgentLens = activeLenses.min { lens1, lens2 in
            // 检查是否过期
            let lens1Expired = lens1.isExpired
            let lens2Expired = lens2.isExpired
            
            // 检查护理液是否需要更换
            let lens1CareFluidNeedsChange = lens1.careFluidReminder?.needsChange ?? false
            let lens2CareFluidNeedsChange = lens2.careFluidReminder?.needsChange ?? false
            
            // 优先级1：过期美瞳 > 未过期美瞳
            if lens1Expired != lens2Expired {
                return lens1Expired && !lens2Expired
            }
            
            // 优先级2：护理液需要更换 > 护理液正常
            if lens1CareFluidNeedsChange != lens2CareFluidNeedsChange {
                return lens1CareFluidNeedsChange && !lens2CareFluidNeedsChange
            }
            
            // 优先级3：如果都过期或都需要更换护理液，比较剩余时间
            let lens1Remaining = lens1.expiryDate.timeIntervalSinceNow
            let lens2Remaining = lens2.expiryDate.timeIntervalSinceNow
            
            // 如果美瞳剩余寿命相近，比较护理液剩余寿命
            if abs(lens1Remaining - lens2Remaining) < 3600 { // 1小时内的差异
                let careFluid1NextChange = lens1.careFluidReminder.map { Calendar.current.date(byAdding: .day, value: $0.frequency, to: $0.changeStartDate) ?? $0.changeStartDate } ?? Date.distantFuture
                let careFluid2NextChange = lens2.careFluidReminder.map { Calendar.current.date(byAdding: .day, value: $0.frequency, to: $0.changeStartDate) ?? $0.changeStartDate } ?? Date.distantFuture
                let careFluid1Remaining = careFluid1NextChange.timeIntervalSinceNow
                let careFluid2Remaining = careFluid2NextChange.timeIntervalSinceNow
                return careFluid1Remaining < careFluid2Remaining
            }
            
            return lens1Remaining < lens2Remaining
        }
        
        guard let urgentLens = mostUrgentLens else {
            print("MainApp: No urgent lens found")
            return
        }
        
        print("MainApp: Selected most urgent lens: '\(urgentLens.name)' - expired: \(urgentLens.isExpired), careFluidNeedsChange: \(urgentLens.careFluidReminder?.needsChange ?? false)")
        print("MainApp: Urgent lens image data size: \(urgentLens.imageData?.count ?? 0) bytes")
        
        // 为Widget创建轻量级版本（只保存最紧急的美瞳）
        let cleanCareFluid = urgentLens.careFluidReminder.map { careFluid in
            CareFluidItem(
                id: careFluid.id,
                createdDate: careFluid.createdDate,
                changeStartDate: careFluid.changeStartDate,
                frequency: careFluid.frequency,
                isProcessed: careFluid.isProcessed
            )
        }
        
        // 压缩图片数据以适合小组件
        var compressedImageData: Data? = nil
        if let originalImageData = urgentLens.imageData, let uiImage = UIImage(data: originalImageData) {
            let compressedImage = compressImageForWidget(uiImage)
            compressedImageData = compressedImage.jpegData(compressionQuality: 0.8)
            print("MainApp: Compressed image data size: \(compressedImageData?.count ?? 0) bytes")
        }
        
        // 为Widget创建版本（包含压缩后的图片数据）
        let widgetLens = LensItem(
            id: urgentLens.id,
            name: urgentLens.name,
            type: urgentLens.type,
            createdDate: urgentLens.createdDate,
            startDate: urgentLens.startDate,
            expiryDate: urgentLens.expiryDate,
            isInStock: urgentLens.isInStock,
            isReplaced: urgentLens.isReplaced,
            imageData: compressedImageData, // 使用压缩后的图片数据
            careFluidReminder: cleanCareFluid
        )
        
        let widgetLenses = [widgetLens]
        
        if let encoded = try? JSONEncoder().encode(widgetLenses) {
            userDefaults?.set(encoded, forKey: "lenses") // Widget数据
            userDefaults?.synchronize()
            print("MainApp: Saved \(widgetLenses.count) lenses to widget storage (size: \(encoded.count) bytes)")
        }
        
        // 通知Widget更新
        WidgetCenter.shared.reloadAllTimelines()
        print("MainApp: Notified widget to reload timelines after saving lenses")
    }
    
    private func loadLenses() {
        let userDefaults = UserDefaults(suiteName: "group.com.twinplanaet.Lens")
        
        // 优先从主应用存储加载
        if let data = userDefaults?.data(forKey: "mainAppLenses") {
            do {
                let decoded = try JSONDecoder().decode([LensItem].self, from: data)
                lenses = decoded
                print("MainApp: Loaded \(lenses.count) lenses from main app storage")
                return
            } catch {
                print("Error decoding main app lenses: \(error)")
            }
        }
        
        // 如果没有主应用数据，尝试从Widget数据恢复（兼容旧版本）
        if let data = userDefaults?.data(forKey: "lenses") {
            do {
                let decoded = try JSONDecoder().decode([LensItem].self, from: data)
                lenses = decoded
                print("MainApp: Loaded \(lenses.count) lenses from widget storage (legacy)")
                // 立即保存到主应用存储
                saveLenses()
                return
            } catch {
                print("Error decoding widget lenses: \(error)")
            }
        }
        
        print("MainApp: No lenses data found, starting with empty list")
        lenses = []
    }
    
    // 监听小组件数据变化
    func syncWithWidgetData() {
        let userDefaults = UserDefaults(suiteName: "group.com.twinplanaet.Lens")
        
        if let data = userDefaults?.data(forKey: "mainAppLenses") {
            do {
                let widgetLenses = try JSONDecoder().decode([LensItem].self, from: data)
                
                // 检查是否有数据变化
                var hasChanges = false
                
                for widgetLens in widgetLenses {
                    if let localIndex = lenses.firstIndex(where: { $0.id == widgetLens.id }) {
                        let localLens = lenses[localIndex]
                        
                        // 检查美瞳状态变化
                        if localLens.isReplaced != widgetLens.isReplaced {
                            lenses[localIndex].isReplaced = widgetLens.isReplaced
                            hasChanges = true
                            print("MainApp: Synced lens replacement status for '\(widgetLens.name)'")
                        }
                        
                        // 检查护理液变化
                        if let widgetCareFluid = widgetLens.careFluidReminder,
                           let localCareFluid = localLens.careFluidReminder {
                            if widgetCareFluid.changeStartDate != localCareFluid.changeStartDate {
                                lenses[localIndex].careFluidReminder = widgetCareFluid
                                hasChanges = true
                                print("MainApp: Synced care fluid reset for '\(widgetLens.name)'")
                            }
                        }
                    }
                }
                
                if hasChanges {
                    // 通知Widget更新
                    WidgetCenter.shared.reloadAllTimelines()
                    updateAppBadge()
                    print("MainApp: Synced changes from widget")
                }
            } catch {
                print("MainApp: Error syncing with widget data: \(error)")
            }
        }
    }
    
    // MARK: - 护理液管理
    
    func addCareFluid(_ careFluid: CareFluidItem) {
        careFluidItems.append(careFluid)
        saveCareFluidItems()
        
        // 设置护理液通知
        NotificationManager.shared.scheduleCareFluidNotification(for: careFluid)
    }
    
    func deleteCareFluid(_ careFluid: CareFluidItem) {
        careFluidItems.removeAll { $0.id == careFluid.id }
        saveCareFluidItems()
        
        // 取消护理液通知
        NotificationManager.shared.cancelCareFluidNotification(for: careFluid)
    }

    // 重置护理液更换进度（changeStartDate 设为当前时间）
    func resetCareFluidChange(_ careFluid: CareFluidItem) {
        if let idx = careFluidItems.firstIndex(where: { $0.id == careFluid.id }) {
            // 保持原 id 和 createdDate，只更新 changeStartDate
            let updatedCareFluid = CareFluidItem(
                id: careFluid.id,
                createdDate: careFluid.createdDate,
                changeStartDate: Date(), // 只更新更换开始时间
                frequency: careFluid.frequency,
                isProcessed: careFluid.isProcessed
            )
            careFluidItems[idx] = updatedCareFluid
            saveCareFluidItems()
            print("MainApp: 已重置护理液 ID: \(careFluid.id)")
            
            // 取消旧通知并设置新通知
            NotificationManager.shared.cancelCareFluidNotification(for: careFluid)
            NotificationManager.shared.scheduleCareFluidNotification(for: updatedCareFluid)
            
            // 取消所有相关的延迟提醒
            cancelCareFluidReminders(for: careFluid.id)
        }
    }
    
    // 取消护理液的延迟提醒
    private func cancelCareFluidReminders(for careFluidId: UUID) {
        print("MainApp: Cancelling care fluid reminders for ID: \(careFluidId)")
        // 这里可以添加取消特定护理液提醒的逻辑
        // 目前我们通过检查护理液状态来避免显示提醒
    }
    
    // 处理护理液（标记为不再使用）
    func processCareFluid(_ careFluid: CareFluidItem) {
        if let idx = careFluidItems.firstIndex(where: { $0.id == careFluid.id }) {
            var updatedItem = careFluidItems[idx]
            updatedItem.isProcessed = true
            careFluidItems[idx] = updatedItem
            saveCareFluidItems()
            updateAppBadge()
            
            // 取消护理液通知
            NotificationManager.shared.cancelCareFluidNotification(for: careFluid)
            
            print("MainApp: 已处理护理液 ID: \(careFluid.id)")
        }
    }
    
    // 重置美瞳关联的护理液提醒
    func resetLensCareFluidReminder(_ lens: LensItem) {
        if let index = lenses.firstIndex(where: { $0.id == lens.id }),
           let careFluidReminder = lens.careFluidReminder {
            
            // 取消旧的护理液通知
            NotificationManager.shared.cancelCareFluidNotification(for: careFluidReminder)
            
            let updatedCareFluid = CareFluidItem(
                id: careFluidReminder.id,
                createdDate: careFluidReminder.createdDate,
                changeStartDate: Date(),
                frequency: careFluidReminder.frequency,
                isProcessed: careFluidReminder.isProcessed
            )
            
            var updatedLens = lens
            updatedLens.careFluidReminder = updatedCareFluid
            lenses[index] = updatedLens
            saveLenses()
            
            // 为重置后的护理液设置新通知
            NotificationManager.shared.scheduleCareFluidNotification(for: updatedCareFluid)
            
            print("MainApp: 已重置美瞳 \(lens.name) 的护理液提醒并设置通知")
        }
    }
    
    // 编辑护理液
    func updateCareFluid(_ careFluid: CareFluidItem) {
        if let idx = careFluidItems.firstIndex(where: { $0.id == careFluid.id }) {
            // 取消旧通知
            NotificationManager.shared.cancelCareFluidNotification(for: careFluidItems[idx])
            
            careFluidItems[idx] = careFluid
            saveCareFluidItems()
            
            // 设置新通知
            NotificationManager.shared.scheduleCareFluidNotification(for: careFluid)
        }
    }
    
    private func saveCareFluidItems() {
        let userDefaults = UserDefaults(suiteName: "group.com.twinplanaet.Lens")
        if let encoded = try? JSONEncoder().encode(careFluidItems) {
            userDefaults?.set(encoded, forKey: "careFluidItems")
            userDefaults?.synchronize() // 强制同步
            print("MainApp: Saved \(careFluidItems.count) care fluid items to App Group")
        }
        // 通知Widget更新
        WidgetCenter.shared.reloadAllTimelines()
        print("MainApp: Notified widget to reload timelines after saving care fluid items")
    }
    
    private func loadCareFluidItems() {
        let userDefaults = UserDefaults(suiteName: "group.com.twinplanaet.Lens")
        print("MainApp: Loading care fluid items from App Group...")
        
        if let data = userDefaults?.data(forKey: "careFluidItems") {
            print("MainApp: Found care fluid data with size: \(data.count) bytes")
            do {
                let decoded = try JSONDecoder().decode([CareFluidItem].self, from: data)
                careFluidItems = decoded
                print("MainApp: Successfully loaded \(careFluidItems.count) care fluid items from App Group")
                
                // 打印每个护理液的详细信息
                for (index, careFluid) in careFluidItems.enumerated() {
                    print("MainApp: Care fluid \(index): frequency=\(careFluid.frequency) days, changeStartDate=\(careFluid.changeStartDate), needsChange=\(careFluid.needsChange), isProcessed=\(careFluid.isProcessed)")
                }
                
                // 为所有未处理且未过期的独立护理液设置通知
                for careFluid in careFluidItems where !careFluid.isProcessed && !careFluid.needsChange {
                    NotificationManager.shared.scheduleCareFluidNotification(for: careFluid)
                }
                
                // 为所有活跃美瞳的护理液设置通知
                scheduleNotificationsForLensCareFluidReminders()
            } catch {
                print("MainApp: Failed to decode care fluid items: \(error)")
                // 尝试解码旧格式的数据
                if let oldItems = try? JSONDecoder().decode([OldCareFluidItem].self, from: data) {
                    careFluidItems = oldItems.map { oldItem in
                        CareFluidItem(
                            id: oldItem.id,
                            createdDate: oldItem.createdDate,
                            changeStartDate: oldItem.startDate, // 使用 startDate 作为初始的 changeStartDate
                            frequency: oldItem.frequency
                        )
                    }
                    print("MainApp: Migrated \(careFluidItems.count) old format care fluid items")
                    saveCareFluidItems() // 保存新格式的数据
                    
                    // 为迁移的护理液设置通知（只设置未过期的）
                    for careFluid in careFluidItems where !careFluid.isProcessed && !careFluid.needsChange {
                        NotificationManager.shared.scheduleCareFluidNotification(for: careFluid)
                    }
                }
            }
        } else {
            print("MainApp: No care fluid items found in App Group")
        }
    }
    
    // 重新加载护理液数据（供外部调用）
    func reloadCareFluidItems() {
        loadCareFluidItems()
        updateAppBadge()
    }
    
    // 为所有活跃美瞳的护理液设置通知
    private func scheduleNotificationsForLensCareFluidReminders() {
        let activeLenses = lenses.filter { !$0.isInStock && !$0.isReplaced }
        let lensCareFluids = activeLenses.compactMap { $0.careFluidReminder }
        
        print("MainApp: Found \(lensCareFluids.count) care fluid reminders from active lenses")
        
        // 为所有未处理且未过期的美瞳关联护理液设置通知
        for careFluid in lensCareFluids where !careFluid.isProcessed && !careFluid.needsChange {
            NotificationManager.shared.scheduleCareFluidNotification(for: careFluid)
            print("MainApp: Scheduled notification for lens care fluid reminder: \(careFluid.id)")
        }
    }
}

extension LensManager {
    // 合并囤货：同名同类型的囤货合并，返回 (name, type, count, sampleLens)
    var groupedStockLenses: [(name: String, type: LensType, count: Int, sample: LensItem)] {
        let stocks = lenses.filter { $0.isInStock }
        let grouped = Dictionary(grouping: stocks) { StockKey(name: $0.name, type: $0.type) }
        return grouped.map { (key, arr) in
            (name: key.name, type: key.type, count: arr.count, sample: arr.first!)
        }.sorted { $0.sample.createdDate < $1.sample.createdDate }
    }
    // 开始使用囤货：减少囤货数量，新增一条正在使用的记录
    func startUsingStockLens(name: String, type: LensType) {
        // 找到最早的囤货
        if let idx = lenses.firstIndex(where: { $0.isInStock && $0.name == name && $0.type == type }) {
            let stock = lenses[idx]
            // 删除囤货
            lenses.remove(at: idx)
            // 新增正在使用
            let newLens = LensItem(name: stock.name, type: stock.type, startDate: Date(), isInStock: false)
            lenses.append(newLens)
            saveLenses()
        }
    }
} 

// MARK: - Widget数据清理
extension LensManager {
    // 清理旧的Widget数据 - 只清理Widget数据，不删除用户数据
    func cleanOldWidgetData() {
        let userDefaults = UserDefaults(suiteName: "group.com.twinplanaet.Lens")
        
        // 检查当前数据大小
        if let data = userDefaults?.data(forKey: "lenses") {
            print("MainApp: Current widget data size: \(data.count) bytes")
            
            // 只有当数据太大时才重新保存轻量级版本
            if data.count > 1024 * 1024 { // 1MB
                print("MainApp: Widget data too large, saving lightweight version")
                saveLenses() // 这会保存轻量级版本
            } else {
                print("MainApp: Widget data size is acceptable")
            }
        } else {
            print("MainApp: No widget data found, saving current data")
            saveLenses()
        }
    }
}