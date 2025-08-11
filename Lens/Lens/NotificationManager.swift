import Foundation
import UIKit
import UserNotifications
import SwiftUI

class NotificationManager: ObservableObject {
    static let shared = NotificationManager()
    
    private init() {}
    
    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound, .criticalAlert]) { granted, error in
            if granted {
                print("通知权限已授权")
            } else {
                print("通知权限被拒绝")
            }
        }
    }
    
    func scheduleNotification(for lens: LensItem) {
        let content = UNMutableNotificationContent()
        content.title = "🔔 美瞳提醒"
        content.body = "您的美瞳「\(lens.name)」❌已过期，请及时更换新的美瞳！"
        content.sound = UNNotificationSound.default
        // 动态计算badge数量，包含美瞳和护理液的总过期数量
        let lensManager = LensManager.shared
        let expiredLensCount = lensManager.lenses.filter { $0.isExpired && !$0.isReplaced }.count
        let expiredCareFluidCount = lensManager.careFluidItems.filter { $0.needsChange && !$0.isProcessed }.count
        content.badge = NSNumber(value: expiredLensCount + expiredCareFluidCount)
        
        // 添加通知动作按钮
        let replaceAction = UNNotificationAction(identifier: "REPLACE_ACTION", title: "已更换", options: [])
        let remindLaterAction = UNNotificationAction(identifier: "REMIND_LATER_ACTION", title: "稍后提醒", options: [])
        
        let category = UNNotificationCategory(identifier: "LENS_REMINDER", actions: [replaceAction, remindLaterAction], intentIdentifiers: [], options: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
        
        content.categoryIdentifier = "LENS_REMINDER"
        
        // 按日期触发
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: lens.expiryDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        
        let request = UNNotificationRequest(identifier: lens.id.uuidString, content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("设置通知失败: \(error)")
            } else {
                print("通知已设置: \(lens.name) - \(lens.expiryDate)")
            }
        }
        
        // 添加重复提醒
        scheduleRepeatReminder(for: lens)
    }
    
    private func scheduleRepeatReminder(for lens: LensItem) {
        // 在过期后1小时、1天、3天再次提醒
        let remindIntervals: [TimeInterval] = [3600, 86400, 259200] // 1小时、1天、3天
        
        for (index, interval) in remindIntervals.enumerated() {
            let content = UNMutableNotificationContent()
            content.title = "⚠️ 美瞳提醒"
            content.body = "您的美瞳「\(lens.name)」❌已过期，请务必及时更换！"
            content.sound = UNNotificationSound.default
            // 动态计算badge数量，包含美瞳和护理液的总过期数量
            let lensManager = LensManager.shared
            let expiredLensCount = lensManager.lenses.filter { $0.isExpired && !$0.isReplaced }.count
            let expiredCareFluidCount = lensManager.careFluidItems.filter { $0.needsChange && !$0.isProcessed }.count
            
            // 计算美瞳关联护理液的过期数量
            let activeLenses = lensManager.lenses.filter { !$0.isInStock && !$0.isReplaced }
            let lensCareFluids = activeLenses.compactMap { $0.careFluidReminder }
            let expiredLensCareFluids = lensCareFluids.filter { $0.needsChange && !$0.isProcessed }.count
            
            content.badge = NSNumber(value: expiredLensCount + expiredCareFluidCount + expiredLensCareFluids)
            
            let triggerDate = lens.expiryDate.addingTimeInterval(interval)
            let calendar = Calendar.current
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: triggerDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            
            let request = UNNotificationRequest(
                identifier: "\(lens.id.uuidString)_repeat_\(index)",
                content: content,
                trigger: trigger
            )
            
            UNUserNotificationCenter.current().add(request) { error in
                if let error = error {
                    print("设置重复提醒失败: \(error)")
                } else {
                    print("重复提醒已设置: \(lens.name) - \(triggerDate)")
                }
            }
        }
    }
    
    func cancelNotification(for lens: LensItem) {
        // 取消主要通知
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [lens.id.uuidString])
        
        // 取消重复提醒
        let repeatIds = (0..<3).map { "\(lens.id.uuidString)_repeat_\($0)" }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: repeatIds)
    }
    
    // 为护理液设置通知
    func scheduleCareFluidNotification(for careFluid: CareFluidItem) {
        let content = UNMutableNotificationContent()
        content.title = "💧 护理液提醒"
        content.body = "您的护理液需要更换了，请及时更换新的护理液！"
        content.sound = UNNotificationSound.default
        // 动态计算badge数量，包含美瞳和护理液的总过期数量
        let lensManager = LensManager.shared
        let expiredLensCount = lensManager.lenses.filter { $0.isExpired && !$0.isReplaced }.count
        let expiredCareFluidCount = lensManager.careFluidItems.filter { $0.needsChange && !$0.isProcessed }.count
        
        // 计算美瞳关联护理液的过期数量
        let activeLenses = lensManager.lenses.filter { !$0.isInStock && !$0.isReplaced }
        let lensCareFluids = activeLenses.compactMap { $0.careFluidReminder }
        let expiredLensCareFluids = lensCareFluids.filter { $0.needsChange && !$0.isProcessed }.count
        
        content.badge = NSNumber(value: expiredLensCount + expiredCareFluidCount + expiredLensCareFluids)
        
        // 添加通知动作按钮
        let replaceAction = UNNotificationAction(identifier: "CARE_FLUID_REPLACE_ACTION", title: "已更换", options: [])
        let remindLaterAction = UNNotificationAction(identifier: "CARE_FLUID_REMIND_LATER_ACTION", title: "稍后提醒", options: [])
        
        let category = UNNotificationCategory(identifier: "CARE_FLUID_REMINDER", actions: [replaceAction, remindLaterAction], intentIdentifiers: [], options: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
        
        content.categoryIdentifier = "CARE_FLUID_REMINDER"
        
        // 按日期触发（护理液下次更换时间）
        let calendar = Calendar.current
        let nextChangeDate = Calendar.current.date(byAdding: .day, value: careFluid.frequency, to: careFluid.changeStartDate) ?? careFluid.changeStartDate
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: nextChangeDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        
        let request = UNNotificationRequest(identifier: "care_fluid_\(careFluid.id.uuidString)", content: content, trigger: trigger)
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("设置护理液通知失败: \(error)")
            } else {
                print("护理液通知已设置: ID \(careFluid.id) - \(nextChangeDate)")
            }
        }
        
        // 添加重复提醒
        scheduleCareFluidRepeatReminder(for: careFluid)
    }
    
    private func scheduleCareFluidRepeatReminder(for careFluid: CareFluidItem) {
        // 在需要更换后1小时、1天、3天再次提醒
        let remindIntervals: [TimeInterval] = [3600, 86400, 259200] // 1小时、1天、3天
        
        for (index, interval) in remindIntervals.enumerated() {
            let content = UNMutableNotificationContent()
            content.title = "⚠️ 护理液提醒"
            content.body = "您的护理液需要更换了，请务必及时更换！"
            content.sound = UNNotificationSound.default
            // 动态计算badge数量，包含美瞳和护理液的总过期数量
            let lensManager = LensManager.shared
            let expiredLensCount = lensManager.lenses.filter { $0.isExpired && !$0.isReplaced }.count
            let expiredCareFluidCount = lensManager.careFluidItems.filter { $0.needsChange && !$0.isProcessed }.count
            
            // 计算美瞳关联护理液的过期数量
            let activeLenses = lensManager.lenses.filter { !$0.isInStock && !$0.isReplaced }
            let lensCareFluids = activeLenses.compactMap { $0.careFluidReminder }
            let expiredLensCareFluids = lensCareFluids.filter { $0.needsChange && !$0.isProcessed }.count
            
            content.badge = NSNumber(value: expiredLensCount + expiredCareFluidCount + expiredLensCareFluids)
            
            let nextChangeDate = Calendar.current.date(byAdding: .day, value: careFluid.frequency, to: careFluid.changeStartDate) ?? careFluid.changeStartDate
            let triggerDate = nextChangeDate.addingTimeInterval(interval)
            let calendar = Calendar.current
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: triggerDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            
            let request = UNNotificationRequest(
                identifier: "care_fluid_\(careFluid.id.uuidString)_repeat_\(index)",
                content: content,
                trigger: trigger
            )
            
            UNUserNotificationCenter.current().add(request) { error in
                if let error = error {
                    print("设置护理液重复提醒失败: \(error)")
                } else {
                    print("护理液重复提醒已设置: ID \(careFluid.id) - \(triggerDate)")
                }
            }
        }
    }
    
    func cancelCareFluidNotification(for careFluid: CareFluidItem) {
        // 取消主要通知
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["care_fluid_\(careFluid.id.uuidString)"])
        
        // 取消重复提醒
        let repeatIds = (0..<3).map { "care_fluid_\(careFluid.id.uuidString)_repeat_\($0)" }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: repeatIds)
    }
    
    func updateAppBadge(expiredCount: Int) {
        DispatchQueue.main.async {
            UIApplication.shared.applicationIconBadgeNumber = expiredCount
        }
    }
    
    // 显示屏幕中间的弹窗
    func showExpiredLensAlert(for lens: LensItem, onReplace: @escaping () -> Void, onRemindLater: @escaping () -> Void) {
        DispatchQueue.main.async {
            guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                  let window = windowScene.windows.first else {
                return
            }
            
            let alert = UIAlertController(
                title: "⚠️ 美瞳提醒",
                message: "您的美瞳「\(lens.name)」已过期，请及时更换新的美瞳！",
                preferredStyle: .alert
            )
            
            // 为弹窗消息设置富文本格式，让"已过期"显示红色
            let messageText = "您的美瞳「\(lens.name)」已过期，请及时更换新的美瞳！"
            let attributedString = NSMutableAttributedString(string: messageText)
            let expiredRange = (messageText as NSString).range(of: "已过期")
            attributedString.addAttribute(.foregroundColor, value: UIColor.red, range: expiredRange)
            alert.setValue(attributedString, forKey: "attributedMessage")
            
            // 已更换按钮
            let replaceAction = UIAlertAction(title: "已更换", style: .default) { _ in
                onReplace()
            }
            
            // 稍后提醒按钮
            let remindLaterAction = UIAlertAction(title: "稍后提醒", style: .default) { _ in
                onRemindLater()
            }
            
            alert.addAction(replaceAction)
            alert.addAction(remindLaterAction)
            
            // 设置默认按钮
            alert.preferredAction = replaceAction
            
            if let presentedViewController = window.rootViewController?.presentedViewController {
                presentedViewController.present(alert, animated: true)
            } else {
                window.rootViewController?.present(alert, animated: true)
            }
        }
    }
    
    // 检查并显示过期美瞳弹窗
    func checkAndShowExpiredLensAlerts(lenses: [LensItem], onReplace: @escaping (LensItem) -> Void, onRemindLater: @escaping (LensItem) -> Void) {
        let expiredLenses = lenses.filter { $0.isExpired && !$0.isReplaced }
        
        guard !expiredLenses.isEmpty else { return }
        
        // 显示第一个过期的美瞳弹窗
        showExpiredLensAlert(for: expiredLenses[0]) {
            onReplace(expiredLenses[0])
            
            // 如果还有其他过期的美瞳，递归显示
            let remainingLenses = Array(expiredLenses.dropFirst())
            if !remainingLenses.isEmpty {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    self.checkAndShowExpiredLensAlerts(lenses: remainingLenses, onReplace: onReplace, onRemindLater: onRemindLater)
                }
            }
        } onRemindLater: {
            onRemindLater(expiredLenses[0])
            
            // 如果还有其他过期的美瞳，递归显示
            let remainingLenses = Array(expiredLenses.dropFirst())
            if !remainingLenses.isEmpty {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    self.checkAndShowExpiredLensAlerts(lenses: remainingLenses, onReplace: onReplace, onRemindLater: onRemindLater)
                }
            }
        }
    }
    
    // 显示屏幕中间的护理液弹窗
    func showExpiredCareFluidAlert(for careFluid: CareFluidItem, onReplace: @escaping () -> Void, onRemindLater: @escaping () -> Void) {
        DispatchQueue.main.async {
            guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                  let window = windowScene.windows.first else {
                return
            }
            
            let alert = UIAlertController(
                title: "⚠️ 护理液提醒",
                message: "您的护理液需要更换了，请及时更换新的护理液！",
                preferredStyle: .alert
            )
            
            // 富文本格式，让"需要更换"显示红色
            let messageText = "您的护理液需要更换了，请及时更换新的护理液！"
            let attributedString = NSMutableAttributedString(string: messageText)
            let changeRange = (messageText as NSString).range(of: "需要更换")
            attributedString.addAttribute(.foregroundColor, value: UIColor.red, range: changeRange)
            alert.setValue(attributedString, forKey: "attributedMessage")
            
            // 已更换按钮
            let replaceAction = UIAlertAction(title: "已更换", style: .default) { _ in
                onReplace()
            }
            // 稍后提醒按钮
            let remindLaterAction = UIAlertAction(title: "稍后提醒", style: .default) { _ in
                onRemindLater()
            }
            alert.addAction(replaceAction)
            alert.addAction(remindLaterAction)
            alert.preferredAction = replaceAction
            
            if let presentedViewController = window.rootViewController?.presentedViewController {
                presentedViewController.present(alert, animated: true)
            } else {
                window.rootViewController?.present(alert, animated: true)
            }
        }
    }

    // 检查并显示需要更换的护理液弹窗
    func checkAndShowExpiredCareFluidAlerts(careFluids: [CareFluidItem], onReplace: @escaping (CareFluidItem) -> Void, onRemindLater: @escaping (CareFluidItem) -> Void) {
        let needChangeFluids = careFluids.filter { $0.needsChange }
        guard !needChangeFluids.isEmpty else { return }
        showExpiredCareFluidAlert(for: needChangeFluids[0]) {
            onReplace(needChangeFluids[0])
            let remaining = Array(needChangeFluids.dropFirst())
            if !remaining.isEmpty {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    self.checkAndShowExpiredCareFluidAlerts(careFluids: remaining, onReplace: onReplace, onRemindLater: onRemindLater)
                }
            }
        } onRemindLater: {
            onRemindLater(needChangeFluids[0])
            let remaining = Array(needChangeFluids.dropFirst())
            if !remaining.isEmpty {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    self.checkAndShowExpiredCareFluidAlerts(careFluids: remaining, onReplace: onReplace, onRemindLater: onRemindLater)
                }
            }
        }
    }
} 
