import Foundation
import StoreKit

class PurchaseManager: ObservableObject {
    static let shared = PurchaseManager()
    
    @Published var isPurchased = false
    @Published var isCheckingPurchase = false
    
    private let productId = "com.twinplanet.Lens.tool"
    private let userDefaults = UserDefaults.standard
    private let appGroupDefaults = UserDefaults(suiteName: "group.com.twinplanaet.Lens")
    
    private init() {
        // 初始化时从本地读取购买状态
        isPurchased = userDefaults.bool(forKey: "widget_purchased")
    }
    
    // 检查购买状态（从App Store验证）
    @MainActor
    func checkPurchaseStatus() async {
        // 如果已经购买过，直接返回
        if isPurchased {
            print("PurchaseManager: 已经购买过，跳过检查")
            return
        }
        
        // 如果已经使用过试用，也跳过检查
        let trialStatus = getTrialStatus()
        if trialStatus.hasUsed {
            print("PurchaseManager: 已经使用过试用，跳过检查")
            return
        }
        
        isCheckingPurchase = true
        
        do {
            // 首先尝试同步App Store数据（自动恢复购买）
            try await AppStore.sync()
            
            // 检查当前交易状态
            for await result in Transaction.currentEntitlements {
                switch result {
                case .verified(let transaction):
                    if transaction.productID == productId {
                        isPurchased = true
                        savePurchaseStatus(true)
                        print("PurchaseManager: 检查到已购买状态")
                        isCheckingPurchase = false
                        return
                    }
                case .unverified:
                    print("PurchaseManager: 发现未验证的交易")
                    continue
                }
            }
            
            // 如果没有找到有效的购买记录，重置状态
            isPurchased = false
            savePurchaseStatus(false)
            print("PurchaseManager: 未找到有效的购买记录")
            
        } catch {
            print("PurchaseManager: 检查购买状态失败: \(error)")
        }
        
        isCheckingPurchase = false
    }
    
    // 恢复购买
    @MainActor
    func restorePurchases() async -> Bool {
        isCheckingPurchase = true
        
        do {
            // 同步 App Store 数据并直接检查购买记录（避免重复调用）
            try await AppStore.sync()
            
            // 直接检查当前交易状态，不再调用 checkPurchaseStatus()
            for await result in Transaction.currentEntitlements {
                switch result {
                case .verified(let transaction):
                    if transaction.productID == productId {
                        isPurchased = true
                        savePurchaseStatus(true)
                        print("PurchaseManager: 恢复购买成功")
                        isCheckingPurchase = false
                        return true
                    }
                case .unverified:
                    print("PurchaseManager: 发现未验证的交易")
                    continue
                }
            }
            
            // 如果没有找到有效的购买记录
            isPurchased = false
            savePurchaseStatus(false)
            print("PurchaseManager: 未找到有效的购买记录")
            isCheckingPurchase = false
            return false
            
        } catch {
            print("PurchaseManager: 恢复购买失败: \(error)")
            isCheckingPurchase = false
            return false
        }
    }
    
    // 保存购买状态到本地和App Group
    private func savePurchaseStatus(_ purchased: Bool) {
        userDefaults.set(purchased, forKey: "widget_purchased")
        appGroupDefaults?.set(purchased, forKey: "widget_purchased")
        appGroupDefaults?.synchronize()
    }
    
    // 手动设置购买状态（用于购买成功后）
    @MainActor
    func setPurchased(_ purchased: Bool) {
        isPurchased = purchased
        savePurchaseStatus(purchased)
    }
    
    // 检查试用状态
    func getTrialStatus() -> (hasUsed: Bool, isValid: Bool) {
        let hasUsedTrial = userDefaults.bool(forKey: "widget_trial_used")
        let trialStartDate = userDefaults.object(forKey: "widget_trial_start") as? Date
        
        let isValid = hasUsedTrial && trialStartDate != nil && 
            Date().timeIntervalSince(trialStartDate!) < 24 * 60 * 60
        
        return (hasUsedTrial, isValid)
    }
    
    // 设置试用状态
    func setTrialUsed() {
        userDefaults.set(true, forKey: "widget_trial_used")
        userDefaults.set(Date(), forKey: "widget_trial_start")
        
        appGroupDefaults?.set(true, forKey: "widget_trial_used")
        appGroupDefaults?.set(Date(), forKey: "widget_trial_start")
        appGroupDefaults?.synchronize()
    }
    
    // 检查是否需要显示购买页面
    func shouldShowPurchasePage() -> Bool {
        // 如果已经购买，不需要显示
        if isPurchased {
            return false
        }
        
        // 如果试用期有效，不需要显示
        let trialStatus = getTrialStatus()
        if trialStatus.isValid {
            return false
        }
        
        // 如果试用期已过期，需要显示
        if trialStatus.hasUsed && !trialStatus.isValid {
            return true
        }
        
        // 如果从未使用过试用，需要显示
        if !trialStatus.hasUsed {
            return true
        }
        
        return false
    }
} 