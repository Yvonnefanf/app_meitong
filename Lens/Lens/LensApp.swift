//
//  LensApp.swift
//  Lens
//
//  Created by Ying Huang on 04/07/2025.
//

import SwiftUI
import UserNotifications
import AppIntents

// AppIntent 定义
@available(iOS 17.0, *)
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
            print("AppIntent: 已标记美瞳为已更换 ID: \(uuid)")
        }
        return .result()
    }
    
    // 标记美瞳为已更换
    private func markLensAsReplacedById(_ id: UUID) {
        let lensManager = LensManager.shared
        if let lens = lensManager.lenses.first(where: { $0.id == id }) {
            lensManager.markAsReplaced(lens)
            print("AppIntent: 已标记美瞳为已更换 ID: \(id)")
        }
    }
}

@available(iOS 17.0, *)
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
            print("AppIntent: 已重置护理液周期 ID: \(uuid)")
        }
        return .result()
    }
    
    // 重置美瞳的护理液周期
    private func resetCareFluidForLensById(_ id: UUID) {
        let lensManager = LensManager.shared
        if let lens = lensManager.lenses.first(where: { $0.id == id }),
           let careFluidReminder = lens.careFluidReminder {
            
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
                id: lens.id,
                name: lens.name,
                type: lens.type,
                createdDate: lens.createdDate,
                startDate: lens.startDate,
                expiryDate: lens.expiryDate,
                isInStock: lens.isInStock,
                isReplaced: lens.isReplaced,
                imageData: lens.imageData,
                careFluidReminder: updatedCareFluid
            )
            
            // 更新数据
            lensManager.updateLens(updatedLens)
            print("AppIntent: 已重置护理液周期 ID: \(id)")
        }
    }
}

@main
struct LensApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var lensManager = LensManager.shared
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(lensManager)
                .preferredColorScheme(.light)
        }
    }
}

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        
        // 立即检查护理液数据
        print("AppDelegate: Application did finish launching")
        let lensManager = LensManager.shared
        print("AppDelegate: LensManager has \(lensManager.careFluidItems.count) care fluid items")
        
        // 启动时清理Widget数据
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            LensManager.shared.cleanOldWidgetData()
        }
        
        // 启动时检查护理液提醒
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            self.checkCareFluidReminders()
        }
        
        // 移除启动时的自动购买状态检查，让用户主动选择恢复购买
        // DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
        //     Task {
        //         let purchaseManager = PurchaseManager.shared
        //         if purchaseManager.shouldShowPurchasePage() {
        //             await purchaseManager.checkPurchaseStatus()
        //         }
        //     }
        // }
        
        return true
    }
    
    // 处理URL跳转
    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        // 处理从Widget跳转过来的URL
        if url.scheme == "lens" {
            print("AppDelegate: Received URL: \(url)")
            
            switch url.host {
            case "widget":
                // 处理小组件购买页面跳转
                print("AppDelegate: Opening widget purchase page")
                // 这里可以添加跳转到小组件购买页面的逻辑
                // 暂时只是打印日志
                
            case "replaceLens":
                // 处理更换美瞳
                if let query = url.query, let lensIdString = query.components(separatedBy: "=").last {
                    if let lensId = UUID(uuidString: lensIdString) {
                        let lensManager = LensManager.shared
                        if let lens = lensManager.lenses.first(where: { $0.id == lensId }) {
                            lensManager.markAsReplaced(lens)
                            print("AppDelegate: Marked lens as replaced: \(lensId)")
                        }
                    }
                }
                
            case "replaceCareFluid":
                // 处理更换护理液
                if let query = url.query, let lensIdString = query.components(separatedBy: "=").last {
                    if let lensId = UUID(uuidString: lensIdString) {
                        let lensManager = LensManager.shared
                        if let lens = lensManager.lenses.first(where: { $0.id == lensId }),
                           let careFluid = lens.careFluidReminder {
                            // 重置护理液周期
                            let updatedCareFluid = CareFluidItem(
                                id: careFluid.id,
                                createdDate: careFluid.createdDate,
                                changeStartDate: Date(), // 重置为当前时间
                                frequency: careFluid.frequency,
                                isProcessed: careFluid.isProcessed
                            )
                            
                            // 更新美瞳的护理液记录
                            let updatedLens = LensItem(
                                id: lens.id,
                                name: lens.name,
                                type: lens.type,
                                createdDate: lens.createdDate,
                                startDate: lens.startDate,
                                expiryDate: lens.expiryDate,
                                isInStock: lens.isInStock,
                                isReplaced: lens.isReplaced,
                                imageData: lens.imageData,
                                careFluidReminder: updatedCareFluid
                            )
                            
                            // 更新数据
                            lensManager.updateLens(updatedLens)
                            print("AppDelegate: Reset care fluid for lens: \(lensId)")
                        }
                    }
                }
                
            case "resetCareFluid":
                // 处理护理液更换（旧版本兼容）
                if let query = url.query, let uuidString = query.components(separatedBy: "=").last {
                    if let uuid = UUID(uuidString: uuidString) {
                        // 重置护理液更换时间
                        let lensManager = LensManager.shared
                        if let careFluid = lensManager.careFluidItems.first(where: { $0.id == uuid }) {
                            lensManager.resetCareFluidChange(careFluid)
                            print("AppDelegate: Reset care fluid change time: \(uuid)")
                        }
                    }
                }
                
            default:
                // 普通的App跳转
                print("AppDelegate: Normal app navigation from widget")
            }
            return true
        }
        return false
    }
    
    // 处理前台通知
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        // 在前台时显示弹窗而不是横幅通知
        DispatchQueue.main.async {
            self.handleNotificationInForeground(notification)
        }
        // 不显示横幅通知
        completionHandler([])
    }
    
    // 处理通知点击
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        switch response.actionIdentifier {
        case "REPLACE_ACTION":
            // 用户点击了"已更换"按钮（美瞳）
            print("用户已更换美瞳")
            // 这里可以添加更多逻辑，比如自动删除过期的美瞳记录
            
        case "REMIND_LATER_ACTION":
            // 用户点击了"稍后提醒"按钮（美瞳）
            print("用户选择稍后提醒")
            // 设置30分钟后再次提醒
            scheduleRemindLater()
            
        case "CARE_FLUID_REPLACE_ACTION":
            // 用户点击了"已更换"按钮（护理液）
            print("用户已更换护理液")
            // 处理护理液更换逻辑
            handleCareFluidReplaceFromNotification(response)
            
        case "CARE_FLUID_REMIND_LATER_ACTION":
            // 用户点击了"稍后提醒"按钮（护理液）
            print("用户选择稍后提醒护理液")
            // 30分钟后再次提醒护理液
            scheduleCareFluidRemindLater()
            
        default:
            // 用户直接点击了通知
            print("用户点击了通知")
            // 延迟显示弹窗，等待应用完全启动
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self.showExpiredLensAlertsFromNotification()
            }
        }
        
        completionHandler()
    }
    
    private func checkCareFluidReminders() {
        let lensManager = LensManager.shared
        print("AppDelegate: Checking care fluid reminders from lens-associated care fluids...")
        
        // 检查所有活跃美瞳关联的护理液
        let activeLenses = lensManager.lenses.filter { !$0.isInStock && !$0.isReplaced }
        let lensCareFluids = activeLenses.compactMap { $0.careFluidReminder }
        
        print("AppDelegate: Found \(lensCareFluids.count) care fluids associated with active lenses")
        
        // 打印所有美瞳关联护理液的详细信息
        for (index, careFluid) in lensCareFluids.enumerated() {
            let nextChangeDate = Calendar.current.date(byAdding: .day, value: careFluid.frequency, to: careFluid.changeStartDate) ?? careFluid.changeStartDate
            let daysSinceChange = Calendar.current.dateComponents([.day], from: careFluid.changeStartDate, to: Date()).day ?? 0
            print("AppDelegate: Lens care fluid \(index): id=\(careFluid.id), frequency=\(careFluid.frequency) days, changeStartDate=\(careFluid.changeStartDate), nextChangeDate=\(nextChangeDate), daysSinceChange=\(daysSinceChange), needsChange=\(careFluid.needsChange)")
        }
        
        let needChangeFluids = lensCareFluids.filter { $0.needsChange }
        print("AppDelegate: Need change fluids count: \(needChangeFluids.count)")
        
        if !needChangeFluids.isEmpty {
            print("AppDelegate: Showing care fluid alert for \(needChangeFluids.count) items")
            NotificationManager.shared.checkAndShowExpiredCareFluidAlerts(
                careFluids: needChangeFluids,
                onReplace: { careFluid in
                    print("AppDelegate: User replaced care fluid: \(careFluid.id)")
                    // 找到对应的美瞳并更新其护理液
                    if let lens = activeLenses.first(where: { $0.careFluidReminder?.id == careFluid.id }) {
                        lensManager.resetLensCareFluidReminder(lens)
                    }
                },
                onRemindLater: { careFluid in
                    print("AppDelegate: User chose remind later for care fluid: \(careFluid.id)")
                    // 30分钟后再次提醒
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1800) {
                        // 重新检查护理液状态，确保它仍然需要更换
                        let currentActiveLenses = lensManager.lenses.filter { !$0.isInStock && !$0.isReplaced }
                        let currentCareFluid = currentActiveLenses.compactMap { $0.careFluidReminder }.first(where: { $0.id == careFluid.id })
                        if let currentCareFluid = currentCareFluid, currentCareFluid.needsChange {
                            print("AppDelegate: Showing delayed care fluid reminder for ID: \(careFluid.id)")
                            NotificationManager.shared.showExpiredCareFluidAlert(
                                for: currentCareFluid,
                                onReplace: { 
                                    if let lens = currentActiveLenses.first(where: { $0.careFluidReminder?.id == careFluid.id }) {
                                        lensManager.resetLensCareFluidReminder(lens)
                                    }
                                },
                                onRemindLater: { self.checkCareFluidReminders() }
                            )
                        } else {
                            print("AppDelegate: Care fluid no longer needs change, skipping delayed reminder for ID: \(careFluid.id)")
                        }
                    }
                }
            )
        } else {
            print("AppDelegate: No care fluids need change")
        }
    }
    

    
    private func handleNotificationInForeground(_ notification: UNNotification) {
        // 在前台时，直接显示弹窗
        showExpiredLensAlertsFromNotification()
    }
    
    private func showExpiredLensAlertsFromNotification() {
        // 获取当前的美瞳管理器数据
        let lensManager = LensManager.shared
        let expiredLenses = lensManager.lenses.filter { $0.isExpired && !$0.isReplaced }
        
        if !expiredLenses.isEmpty {
            NotificationManager.shared.checkAndShowExpiredLensAlerts(
                lenses: expiredLenses,
                onReplace: { lens in
                    lensManager.markAsReplaced(lens)
                },
                onRemindLater: { lens in
                    // 30分钟后再次提醒
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1800) {
                        if lensManager.lenses.contains(where: { $0.id == lens.id && $0.isExpired && !$0.isReplaced }) {
                            NotificationManager.shared.showExpiredLensAlert(
                                for: lens,
                                onReplace: { lensManager.markAsReplaced(lens) },
                                onRemindLater: {  }
                            )
                        }
                    }
                }
            )
        }
    }
    
    private func scheduleRemindLater() {
        let content = UNMutableNotificationContent()
        content.title = "⚠️ 美瞳提醒"
        content.body = "别忘记更换您的过期美瞳哦！"
        content.sound = UNNotificationSound.default
        content.badge = 1
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1800, repeats: false) // 30分钟
        let request = UNNotificationRequest(identifier: "REMIND_LATER", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
    }
    
    private func handleCareFluidReplaceFromNotification(_ response: UNNotificationResponse) {
        // 从通知中提取护理液ID
        let notificationId = response.notification.request.identifier
        if notificationId.hasPrefix("care_fluid_") {
            let careFluidIdString = String(notificationId.dropFirst("care_fluid_".count))
            // 移除可能的 "_repeat_X" 后缀
            let cleanCareFluidIdString = careFluidIdString.components(separatedBy: "_repeat_").first ?? careFluidIdString
            
            if let careFluidId = UUID(uuidString: cleanCareFluidIdString) {
                let lensManager = LensManager.shared
                
                // 首先检查独立护理液
                if let careFluid = lensManager.careFluidItems.first(where: { $0.id == careFluidId }) {
                    lensManager.processCareFluid(careFluid)
                    print("AppDelegate: Processed independent care fluid from notification: \(careFluidId)")
                } else {
                    // 检查美瞳关联护理液
                    let activeLenses = lensManager.lenses.filter { !$0.isInStock && !$0.isReplaced }
                    if let lens = activeLenses.first(where: { $0.careFluidReminder?.id == careFluidId }) {
                        lensManager.resetLensCareFluidReminder(lens)
                        print("AppDelegate: Reset lens care fluid reminder from notification: \(careFluidId)")
                    } else {
                        print("AppDelegate: Care fluid not found for ID: \(careFluidId)")
                    }
                }
            }
        }
    }
    
    private func scheduleCareFluidRemindLater() {
        let content = UNMutableNotificationContent()
        content.title = "💧 护理液提醒"
        content.body = "别忘记更换您的护理液哦！"
        content.sound = UNNotificationSound.default
        content.badge = 1
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1800, repeats: false) // 30分钟
        let request = UNNotificationRequest(identifier: "CARE_FLUID_REMIND_LATER", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request)
    }
}
