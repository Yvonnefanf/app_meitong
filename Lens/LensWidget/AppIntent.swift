//
//  AppIntent.swift
//  LensWidget
//
//  Created by Ying Huang on 26/07/2025.
//

import WidgetKit
import AppIntents

@available(iOSApplicationExtension 17.0, *)
struct ConfigurationAppIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Configuration" }
    static var description: IntentDescription { "This is an example widget." }

    // An example configurable parameter.
    @Parameter(title: "Favorite Emoji", default: "😃")
    var favoriteEmoji: String
}

struct ResetCareFluidIntent: AppIntent {
    static var title: LocalizedStringResource = "重置护理液"
    static var description: LocalizedStringResource = "重置指定护理液的更换时间"
    
    @Parameter(title: "护理液 ID")
    var careFluidId: String

    init() {
        self.careFluidId = ""
    }
    
    init(careFluidId: UUID) {
        self.careFluidId = careFluidId.uuidString
    }

    func perform() async throws -> some IntentResult {
        // 重置护理液数据
        if let uuid = UUID(uuidString: careFluidId) {
            resetCareFluidChangeById(uuid)
            print("AppIntent: 已重置护理液 ID: \(uuid)")
        }
        // 刷新所有 Widget
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
    
    // 简化的护理液重置方法
    private func resetCareFluidChangeById(_ id: UUID) {
        let userDefaults = UserDefaults(suiteName: "group.com.twinplanaet.Lens")
        guard let data = userDefaults?.data(forKey: "careFluidItems") else { 
            print("AppIntent: No careFluidItems data found")
            return 
        }
        
        do {
            var items = try JSONDecoder().decode([CareFluidItem].self, from: data)
            if let index = items.firstIndex(where: { $0.id == id }) {
                let item = items[index]
                let updatedItem = CareFluidItem(
                    id: item.id,
                    createdDate: item.createdDate,
                    changeStartDate: Date(), // 重置为当前时间
                    frequency: item.frequency,
                    isProcessed: item.isProcessed
                )
                items[index] = updatedItem
                
                // 保存数据
                if let encoded = try? JSONEncoder().encode(items) {
                    userDefaults?.set(encoded, forKey: "careFluidItems")
                    userDefaults?.synchronize()
                    print("AppIntent: 已重置护理液 ID: \(id)")
                }
            }
        } catch {
            print("AppIntent: Error resetting care fluid: \(error)")
        }
    }
}

@available(iOSApplicationExtension 17.0, *)
struct ReplaceLensIntent: AppIntent {
    static var title: LocalizedStringResource = "更换美瞳"
    static var description: LocalizedStringResource = "标记美瞳为已更换"
    
    @Parameter(title: "美瞳 ID")
    var lensId: String

    init() {
        self.lensId = ""
    }
    
    init(lensId: String) {
        self.lensId = lensId
    }

    func perform() async throws -> some IntentResult {
        // 标记美瞳为已更换
        if let uuid = UUID(uuidString: lensId) {
            markLensAsReplacedById(uuid)
            print("Widget AppIntent: 已标记美瞳为已更换 ID: \(uuid)")
            
            // 立即触发主应用数据同步
            triggerMainAppDataSync()
        }
        // 刷新所有 Widget
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
    
    // 触发主应用数据同步
    private func triggerMainAppDataSync() {
        let userDefaults = UserDefaults(suiteName: "group.com.twinplanaet.Lens")
        userDefaults?.set(Date(), forKey: "widgetDataUpdateTrigger")
        userDefaults?.synchronize()
        print("Widget AppIntent: Triggered main app data sync")
        
        // 等待一段时间确保主应用能接收到信号
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            // 再次检查并清除触发信号
            if let triggerDate = userDefaults?.object(forKey: "widgetDataUpdateTrigger") as? Date {
                print("Widget AppIntent: Trigger signal still exists after 2 seconds, clearing it")
                userDefaults?.removeObject(forKey: "widgetDataUpdateTrigger")
                userDefaults?.synchronize()
            }
        }
    }
    
    // 标记美瞳为已更换
    private func markLensAsReplacedById(_ id: UUID) {
        let userDefaults = UserDefaults(suiteName: "group.com.twinplanaet.Lens")
        
        // 首先更新主应用数据
        guard let mainData = userDefaults?.data(forKey: "mainAppLenses") else { 
            print("Widget AppIntent: No mainAppLenses data found")
            return 
        }
        
        do {
            var mainLenses = try JSONDecoder().decode([LensItem].self, from: mainData)
            if let index = mainLenses.firstIndex(where: { $0.id == id }) {
                let oldLens = mainLenses[index]
                
                // 标记为已更换（这会触发主应用的 markAsReplaced 逻辑）
                let updatedLens = LensItem(
                    id: oldLens.id,
                    name: oldLens.name,
                    type: oldLens.type,
                    createdDate: oldLens.createdDate,
                    startDate: oldLens.startDate,
                    expiryDate: oldLens.expiryDate,
                    isInStock: oldLens.isInStock,
                    isReplaced: true, // 标记为已更换
                    imageData: oldLens.imageData,
                    careFluidReminder: oldLens.careFluidReminder
                )
                mainLenses[index] = updatedLens
                
                // 保存主应用数据
                if let encoded = try? JSONEncoder().encode(mainLenses) {
                    userDefaults?.set(encoded, forKey: "mainAppLenses")
                    userDefaults?.synchronize()
                    print("Widget AppIntent: 已标记美瞳为已更换 ID: \(id)")
                }
                
                // 更新小组件数据 - 重新计算最紧急的美瞳
                let activeLenses = mainLenses.filter { !$0.isInStock && !$0.isReplaced }
                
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
                
                if let urgentLens = mostUrgentLens {
                    // 保存最紧急的美瞳到小组件数据（包含图片）
                    let widgetLens = LensItem(
                        id: urgentLens.id,
                        name: urgentLens.name,
                        type: urgentLens.type,
                        createdDate: urgentLens.createdDate,
                        startDate: urgentLens.startDate,
                        expiryDate: urgentLens.expiryDate,
                        isInStock: urgentLens.isInStock,
                        isReplaced: urgentLens.isReplaced,
                        imageData: urgentLens.imageData, // 包含图片数据
                        careFluidReminder: urgentLens.careFluidReminder
                    )
                    let widgetLenses = [widgetLens]
                    if let encoded = try? JSONEncoder().encode(widgetLenses) {
                        userDefaults?.set(encoded, forKey: "lenses")
                        userDefaults?.synchronize()
                        print("Widget AppIntent: 更新小组件数据，最紧急美瞳: '\(urgentLens.name)'")
                    }
                } else {
                    print("Widget AppIntent: 没有找到活跃的美瞳")
                }
            }
        } catch {
            print("Widget AppIntent: Error marking lens as replaced: \(error)")
        }
    }
}

@available(iOSApplicationExtension 17.0, *)
struct ReplaceCareFluidIntent: AppIntent {
    static var title: LocalizedStringResource = "更换护理液"
    static var description: LocalizedStringResource = "重置美瞳的护理液周期"
    
    @Parameter(title: "美瞳 ID")
    var lensId: String

    init() {
        self.lensId = ""
    }
    
    init(lensId: String) {
        self.lensId = lensId
    }

    func perform() async throws -> some IntentResult {
        // 重置护理液周期
        if let uuid = UUID(uuidString: lensId) {
            resetCareFluidForLensById(uuid)
            print("Widget AppIntent: 已重置护理液周期 ID: \(uuid)")
            
            // 立即触发主应用数据同步
            triggerMainAppDataSync()
        }
        // 刷新所有 Widget
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
    
    // 触发主应用数据同步
    private func triggerMainAppDataSync() {
        let userDefaults = UserDefaults(suiteName: "group.com.twinplanaet.Lens")
        userDefaults?.set(Date(), forKey: "widgetDataUpdateTrigger")
        userDefaults?.synchronize()
        print("Widget AppIntent: Triggered main app data sync")
        
        // 等待一段时间确保主应用能接收到信号
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            // 再次检查并清除触发信号
            if let triggerDate = userDefaults?.object(forKey: "widgetDataUpdateTrigger") as? Date {
                print("Widget AppIntent: Trigger signal still exists after 2 seconds, clearing it")
                userDefaults?.removeObject(forKey: "widgetDataUpdateTrigger")
                userDefaults?.synchronize()
            }
        }
    }
    
    // 重置美瞳的护理液周期
    private func resetCareFluidForLensById(_ id: UUID) {
        let userDefaults = UserDefaults(suiteName: "group.com.twinplanaet.Lens")
        
        // 首先更新主应用数据
        guard let mainData = userDefaults?.data(forKey: "mainAppLenses") else { 
            print("Widget AppIntent: No mainAppLenses data found")
            return 
        }
        
        do {
            var mainLenses = try JSONDecoder().decode([LensItem].self, from: mainData)
            if let index = mainLenses.firstIndex(where: { $0.id == id }),
               let careFluidReminder = mainLenses[index].careFluidReminder {
                
                let oldLens = mainLenses[index]
                
                // 创建新的护理液记录，重置开始时间
                let updatedCareFluid = CareFluidItem(
                    id: careFluidReminder.id,
                    createdDate: careFluidReminder.createdDate,
                    changeStartDate: Date(), // 重置为当前时间
                    frequency: careFluidReminder.frequency,
                    isProcessed: careFluidReminder.isProcessed
                )
                
                // 创建更新后的美瞳记录
                let updatedLens = LensItem(
                    id: oldLens.id,
                    name: oldLens.name,
                    type: oldLens.type,
                    createdDate: oldLens.createdDate,
                    startDate: oldLens.startDate,
                    expiryDate: oldLens.expiryDate,
                    isInStock: oldLens.isInStock,
                    isReplaced: oldLens.isReplaced,
                    imageData: oldLens.imageData,
                    careFluidReminder: updatedCareFluid
                )
                
                mainLenses[index] = updatedLens
                
                // 保存主应用数据
                if let encoded = try? JSONEncoder().encode(mainLenses) {
                    userDefaults?.set(encoded, forKey: "mainAppLenses")
                    userDefaults?.synchronize()
                    print("Widget AppIntent: 已重置护理液周期 ID: \(id)")
                }
                
                // 直接更新小组件数据 - 需要重新计算最紧急的美瞳
                // 首先读取所有主应用数据
                guard let allMainData = userDefaults?.data(forKey: "mainAppLenses") else {
                    print("Widget AppIntent: No mainAppLenses data found for widget update")
                    return
                }
                
                do {
                    let allMainLenses = try JSONDecoder().decode([LensItem].self, from: allMainData)
                    let activeLenses = allMainLenses.filter { !$0.isInStock && !$0.isReplaced }
                    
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
                    
                    if let urgentLens = mostUrgentLens {
                        // 保存最紧急的美瞳到小组件数据（包含图片）
                        let widgetLens = LensItem(
                            id: urgentLens.id,
                            name: urgentLens.name,
                            type: urgentLens.type,
                            createdDate: urgentLens.createdDate,
                            startDate: urgentLens.startDate,
                            expiryDate: urgentLens.expiryDate,
                            isInStock: urgentLens.isInStock,
                            isReplaced: urgentLens.isReplaced,
                            imageData: urgentLens.imageData, // 包含图片数据
                            careFluidReminder: urgentLens.careFluidReminder
                        )
                        let widgetLenses = [widgetLens]
                        if let encoded = try? JSONEncoder().encode(widgetLenses) {
                            userDefaults?.set(encoded, forKey: "lenses")
                            userDefaults?.synchronize()
                            print("Widget AppIntent: 更新小组件数据，最紧急美瞳: '\(urgentLens.name)'")
                        }
                    } else {
                        print("Widget AppIntent: 没有找到活跃的美瞳")
                    }
                } catch {
                    print("Widget AppIntent: Error updating widget data: \(error)")
                }
            }
        } catch {
            print("Widget AppIntent: Error resetting care fluid for lens: \(error)")
        }
    }
}