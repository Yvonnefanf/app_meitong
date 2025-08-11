import Foundation

// 简化的数据模型，用于Widget
struct LensItem: Codable {
    let id: UUID
    let name: String
    let type: LensType
    let createdDate: Date
    let startDate: Date
    let expiryDate: Date
    let isInStock: Bool
    let isReplaced: Bool
    let imageData: Data? // 保持与主应用兼容，但小组件不使用
    let careFluidReminder: CareFluidItem? // 关联的护理液提醒
    
    var isExpired: Bool {
        if isInStock { return false }
        return Date() >= expiryDate
    }
    
    // 使用进度（0-1）
    var usageProgress: Double {
        guard !isInStock else { return 0.0 }
        let totalTime = type.days * 24 * 60 * 60
        let elapsedTime = Date().timeIntervalSince(startDate)
        return min(1.0, elapsedTime / totalTime)
    }
}

struct CareFluidItem: Codable {
    let id: UUID
    let createdDate: Date
    let changeStartDate: Date // 更换开始时间
    let frequency: Int
    var isProcessed: Bool = false // 是否已处理
    
    var needsChange: Bool {
        let daysSinceChangeStart = Calendar.current.dateComponents([.day], from: changeStartDate, to: Date()).day ?? 0
        return daysSinceChangeStart >= frequency
    }
    
    // 更换进度（0-1）
    var changeProgress: Double {
        let totalTime = TimeInterval(frequency * 24 * 60 * 60)
        let elapsedTime = Date().timeIntervalSince(changeStartDate)
        return min(1.0, elapsedTime / totalTime)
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

enum LensType: String, Codable, CaseIterable {
    case daily = "日抛"
    case biweekly = "双周抛"
    case weekly = "周抛"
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
                print("Widget: Unknown lens type: \(rawValue), defaulting to daily")
                self = .daily
            }
        }
    }
    
    var days: Double {
        switch self {
        case .daily: return 1.0
        case .biweekly: return 14.0
        case .weekly: return 7.0
        case .monthly: return 30.0
        case .quarterly: return 90.0
        case .halfYearly: return 180.0
        case .yearly: return 365.0
        }
    }
} 
